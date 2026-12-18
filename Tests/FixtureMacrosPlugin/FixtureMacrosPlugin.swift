import SwiftCompilerPlugin
import SwiftSyntax
import SwiftSyntaxMacros

struct AddValueMacro: MemberMacro {
    static func expansion(
        of node: AttributeSyntax,
        providingMembersOf declaration: some DeclGroupSyntax,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [DeclSyntax] {
        ["var generatedValue: Int { 42 }"]
    }
}

@main
struct FixtureMacrosPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [AddValueMacro.self]
}
