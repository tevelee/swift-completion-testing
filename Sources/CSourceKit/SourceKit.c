#include "CSourceKit.h"
#include <dlfcn.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

// The toolchain ships the library without the C headers on macOS.
// sourcekitd_variant_t is an opaque three-word value returned by value.
typedef struct { uint64_t data[3]; } Variant;

static void (*initialize)(void);
static void (*shutdown_service)(void);
static void *(*create_request)(const char *, char **);
static void (*release_request)(void *);
static void *(*send_request)(void *);
static void (*dispose_response)(void *);
static bool (*is_error)(void *);
static const char *(*error_description)(void *);
static Variant (*get_value)(void *);
static char *(*copy_json)(Variant);

char *ct_sourcekit_load(const char *library) {
    void *handle = dlopen(library, RTLD_LOCAL | RTLD_NOW);
    if (!handle) return strdup(dlerror());
#define LOAD(target, name) do { \
    target = dlsym(handle, "sourcekitd_" #name); \
    if (!target) { \
        char *error = strdup(dlerror()); \
        dlclose(handle); \
        return error; \
    } \
} while (0)
    LOAD(initialize, initialize);
    LOAD(shutdown_service, shutdown);
    LOAD(create_request, request_create_from_yaml);
    LOAD(release_request, request_release);
    LOAD(send_request, send_request_sync);
    LOAD(dispose_response, response_dispose);
    LOAD(is_error, response_is_error);
    LOAD(error_description, response_error_get_description);
    LOAD(get_value, response_get_value);
    LOAD(copy_json, variant_json_description_copy);
#undef LOAD
    initialize();
    atexit(shutdown_service);
    return NULL;
}

char *ct_sourcekit_request(const char *yaml, char **error) {
    void *request = create_request(yaml, error);
    if (!request) return NULL;
    void *response = send_request(request);
    release_request(request);
    if (!response) return NULL;
    char *result = NULL;
    if (is_error(response)) {
        const char *message = error_description(response);
        if (message) *error = strdup(message);
    } else {
        result = copy_json(get_value(response));
    }
    dispose_response(response);
    return result;
}
