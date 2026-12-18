#pragma once

// Initialize once, before issuing requests. The error strings and JSON are
// owned by the caller and must be released with free().
char *ct_sourcekit_load(const char *library);
char *ct_sourcekit_request(const char *yaml, char **error);
