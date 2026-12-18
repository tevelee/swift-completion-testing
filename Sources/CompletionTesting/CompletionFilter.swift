/// A reusable predicate for raw queries and completion assertions.
public struct CompletionFilter: Sendable {
    private let predicate: @Sendable (Completion) -> Bool

    public init(_ predicate: @escaping @Sendable (Completion) -> Bool) {
        self.predicate = predicate
    }

    public func callAsFunction(_ item: Completion) -> Bool { predicate(item) }

    /// Keep suggestions that pass both filters.
    public func and(_ other: Self) -> Self { Self { self($0) && other($0) } }

    /// Keep suggestions that pass either filter.
    public func or(_ other: Self) -> Self { Self { self($0) || other($0) } }

    /// Exclude suggestions that pass the filter.
    public static func not(_ filter: Self) -> Self { Self { !filter($0) } }

    /// Match a base name across overloads, or a full name including argument labels.
    public static func named(_ name: String) -> Self {
        Self { $0.baseName == name || $0.name == name }
    }

    public static func module(_ name: String) -> Self { Self { $0.module == name } }
    public static func declaredBy(_ name: String) -> Self { Self { $0.declaringType == name } }

    private static func declarations(_ kinds: String...) -> Self {
        let identifiers = Set(kinds.map { "source.lang.swift.decl." + $0 })
        return Self { identifiers.contains($0.kind) }
    }

    public static let all = Self { _ in true }
    public static let staticMethods = Self { $0.isStaticMethod }
    public static let instanceMethods = declarations("function.method.instance")
    public static let methods = instanceMethods.or(.staticMethods)
    public static let properties = declarations("var.instance", "var.class", "var.static")
    public static let enumCases = Self { $0.isEnumCase }
    public static let keywords = Self { $0.kind == "source.lang.swift.keyword" }
    public static let protocols = declarations("protocol")
    public static let associatedTypes = declarations("associatedtype")
    /// Nominal types, protocols, type aliases, associated types and generic parameters.
    public static let types = declarations(
        "actor", "class", "enum", "struct", "protocol", "typealias", "associatedtype", "generic_type_param")
}
