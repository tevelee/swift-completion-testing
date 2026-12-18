/// Controls comments identifying the declarations behind completion suggestions.
public enum CompletionOrigins: Sendable {
    /// Keep the snapshot independent of where suggestions are declared. This is the default.
    case never
    /// Annotate matching suggestions from distinct scopes, after applying the filter.
    case conflicts
    /// Include the origin of every suggestion where SourceKit provides one.
    case always

    func lines(for items: [Completion], format: CompletionFormat) -> Set<String> {
        guard self != .never else { return Set(items.map(format.render)) }

        // Full signatures can disambiguate overloads, but the labels still conflict at the call site.
        let groups = Dictionary(grouping: items) { format == .names ? $0.baseName : $0.name }
        var lines: Set<String> = []
        for group in groups.values {
            let annotate = self == .always || Set(group.compactMap(\.origin)).count > 1
            for (line, suggestions) in Dictionary(grouping: group, by: format.render) {
                let scopes = Set(suggestions.compactMap(\.origin)).sorted()
                if annotate && !scopes.isEmpty {
                    lines.insert(line + " // " + scopes.joined(separator: ", "))
                } else {
                    lines.insert(line)
                }
            }
        }
        return lines
    }
}

extension Completion {
    /// Show the module separately because a module can extend a type from another module.
    fileprivate var origin: String? {
        guard let module, !module.isEmpty, module != "main" else { return declaringType }
        guard let declaringType else { return module }
        return "\(declaringType) (\(module))"
    }
}
