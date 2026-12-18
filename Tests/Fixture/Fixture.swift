public protocol Route<Vertex> { associatedtype Vertex }
public protocol SpanningTree<Vertex> { associatedtype Vertex }

public struct Search<Vertex>: Route {}
public struct Tree<Vertex>: SpanningTree {}

extension Route {
    public static func shortest<V>() -> Self where Self == Search<V> { Search() }
    public static func shortest<V>(limit: Int) -> Self where Self == Search<V> { Search() }
}

extension SpanningTree {
    public static func prim<V>() -> Self where Self == Tree<V> { Tree() }
    public static func kruskal<V>() -> Self where Self == Tree<V> { Tree() }
}

public func route(using strategy: some Route<Int>) {}
public func tree(using strategy: some SpanningTree<Int>) {}
