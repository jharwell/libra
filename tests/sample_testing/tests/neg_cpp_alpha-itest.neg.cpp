// Negative compile test: must FAIL to compile. The static assertion message
// is identical across GCC and Clang, so it is safe to match in .expected.
static_assert(sizeof(int) == 0, "libra-negative-cpp-marker");
