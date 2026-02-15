
interface KeyValueDict[K, V]
  // Minimal functions
  fun apply(k: box->K!): this->V ?

  fun ref update(k: box->K!, value: V): (V^ | None)

  fun contains(k: box->K!): Bool

  fun ref remove(k: box->K!): (K^, V^)

  fun size(): USize

  // Should we have a stricter constraint on the iterator?
  fun keys(): Iterator[K] ref^

  // Optimizations with minimal default implementations
  fun ref insert_if_absent(k: box->K!, value: V): (V^ | None) =>
    if not contains(k) then
      update(k, consume value)
    end

  fun get_or_else(k: box->K!, alt: this->V): this->V =>
    try apply(k)? else alt end
