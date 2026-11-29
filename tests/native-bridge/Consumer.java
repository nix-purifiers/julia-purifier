/* SPDX-License-Identifier: MIT */
import java.lang.foreign.Arena;
import java.lang.foreign.FunctionDescriptor;
import java.lang.foreign.Linker;
import java.lang.foreign.SymbolLookup;
import java.lang.foreign.ValueLayout;

class Consumer {
    public static void main(String[] args) throws Throwable {
        var symbols = SymbolLookup.libraryLookup(args[0], Arena.global());
        var linker = Linker.nativeLinker();
        var noArgs = FunctionDescriptor.of(ValueLayout.JAVA_INT);
        var init = linker.downcallHandle(symbols.find("native_init").orElseThrow(), noArgs);
        var answer = linker.downcallHandle(symbols.find("native_answer").orElseThrow(),
            FunctionDescriptor.of(ValueLayout.JAVA_INT, ValueLayout.JAVA_INT));
        var shutdown = linker.downcallHandle(symbols.find("native_shutdown").orElseThrow(), noArgs);
        if ((int) init.invokeExact() != 0) throw new AssertionError("Julia initialization");
        for (int i = 0; i < 100; ++i) {
            if ((int) answer.invokeExact(41) != 42) throw new AssertionError(i);
        }
        if ((int) answer.invokeExact(Integer.MAX_VALUE) != -2) throw new AssertionError("overflow");
        if ((int) shutdown.invokeExact() != 0) throw new AssertionError("Julia shutdown");
        if ((int) answer.invokeExact(41) != -1) throw new AssertionError("call after shutdown");
    }
}
