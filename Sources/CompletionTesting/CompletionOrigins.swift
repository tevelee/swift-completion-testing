/// Controls comments identifying the declarations behind completion suggestions.
public enum CompletionOrigins: Sendable {
    /// Keep the snapshot independent of where suggestions are declared. This is the default.
    case never
    /// Annotate matching suggestions from distinct scopes, after applying the filter.
    case conflicts
    /// Include the origin of every suggestion where SourceKit provides one.
    case always

    /// Compute conflicts across all filtered results before limiting the displayed suggestions.
    func lines(for items: [Completion], format: CompletionFormat, limit: Int? = nil) -> [String] {
        let rendered = items.map(format.render)
        var lines = rendered
        if self != .never {
            // Different overloads can share labels even when their full signatures differ.
            let groups = Dictionary(grouping: items.indices) { format == .names ? items[$0].baseName : items[$0].name }
            for group in groups.values {
                guard self == .always || Set(group.compactMap { items[$0].origin }).count > 1 else { continue }
                for indices in Dictionary(grouping: group, by: { rendered[$0] }).values {
                    let scopes = Set(indices.compactMap { items[$0].origin }).sorted()
                    if scopes.isEmpty { continue }
                    let comment = " // " + scopes.joined(separator: ", ")
                    for index in indices { lines[index] += comment }
                }
            }
        }
        guard let limit else { return Set(lines).sorted() }
        var seen: Set<String> = []
        var ranked: [String] = []
        for line in lines where seen.insert(line).inserted {
            ranked.append(line)
            if ranked.count == limit { break }
        }
        return ranked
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
