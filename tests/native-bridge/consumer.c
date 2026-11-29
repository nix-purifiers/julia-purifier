/* SPDX-License-Identifier: MIT */
#include <assert.h>
#include <limits.h>
#include "bridge.h"

int main(void)
{
    assert(native_answer(41) == -1);
    assert(native_init() == 0);
    assert(native_init() == -1);
    for (int i = 0; i < 100; ++i)
        assert(native_answer(41) == 42);
    assert(native_answer(INT_MAX) == -2);
    assert(native_answer(41) == 42);
    assert(native_shutdown() == 0);
    assert(native_shutdown() == -1);
    assert(native_init() == -1);
}
