# SPDX-License-Identifier: MIT
import ctypes
import sys
import threading
from pathlib import Path

from cffi import FFI

if sys.argv[3] == "ctypes":
    bridge = ctypes.CDLL(sys.argv[1])
else:
    ffi = FFI()
    ffi.cdef("int native_init(void); int native_answer(int); int native_shutdown(void);")
    bridge = ffi.dlopen(sys.argv[1])

assert bridge.native_init() == 0
assert [bridge.native_answer(41) for _ in range(100)] == [42] * 100
assert bridge.native_answer(2147483647) == -2
outcomes = []
thread = threading.Thread(target=lambda: outcomes.append(bridge.native_answer(41)))
thread.start()
thread.join()
assert outcomes == [-1]
mapped = {
    Path(line.split(maxsplit=5)[5]).resolve()
    for line in Path("/proc/self/maps").read_text().splitlines()
    if "/libjulia.so." in line
}
assert len(mapped) == 1 and next(iter(mapped)).is_relative_to(sys.argv[2]), mapped
assert bridge.native_shutdown() == 0
assert bridge.native_answer(41) == -1
assert bridge.native_init() == -1
