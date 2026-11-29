/* SPDX-License-Identifier: MIT */
#define _GNU_SOURCE 1
#include <dlfcn.h>
#include <pthread.h>
#include <julia.h>
#include "bridge.h"

static pthread_t owner;
static enum { NEW, STARTING, RUNNING, FINISHED } state;

int native_init(void)
{
    if (state != NEW)
        return -1;
    Dl_info sdk;
    if (!dladdr(jl_init, &sdk) || !dlopen(sdk.dli_fname, RTLD_NOW | RTLD_GLOBAL | RTLD_NODELETE))
        return -2;
    owner = pthread_self();
    state = STARTING;
    int argc = 3;
    char command[] = "julia";
    char signals[] = "--handle-signals=yes";
    char startup[] = "--startup-file=no";
    char *arguments[] = {command, signals, startup, NULL};
    char **argv = arguments;
    jl_parse_opts(&argc, &argv);
    jl_init();
    if (!jl_eval_string(
            "using HelloPurifier, Libdl\n"
            "@assert realpath(pathof(HelloPurifier)) == realpath(joinpath(ENV[\"JULIA_PROJECT\"], \"src\", \"HelloPurifier.jl\"))\n"
            "iconv = only(filter(m -> nameof(m) == :Libiconv_jll, collect(values(Base.loaded_modules))))\n"
            "loaded_iconv = realpath(Libdl.dlpath(iconv.libiconv))\n"
            "@assert any(p -> startswith(loaded_iconv, joinpath(p, \"artifacts\") * \"/\"), DEPOT_PATH)\n"
            "function bridge_answer(x::Int32)\n"
            "    name = string(x)\n"
            "    greeting = HelloPurifier.greeting(name)\n"
            "    GC.gc()\n"
            "    payload = HelloPurifier.JSON.parse(greeting)\n"
            "    @assert payload[\"greeting\"] == \"Hello, \" * name\n"
            "    @assert payload[\"utf16le\"] == 2 * length(name)\n"
            "    Base.Checked.checked_add(x, Int32(1))\n"
            "end\n")) {
        jl_exception_clear();
        jl_atexit_hook(1);
        state = FINISHED;
        return -3;
    }
    state = RUNNING;
    return 0;
}

int native_answer(int value)
{
    if (state != RUNNING || !pthread_equal(owner, pthread_self()))
        return -1;
    jl_value_t *argument = jl_box_int32(value);
    JL_GC_PUSH1(&argument);
    jl_value_t *result = jl_call1(jl_get_function(jl_main_module, "bridge_answer"), argument);
    int output = -2;
    if (result && jl_typeis(result, jl_int32_type))
        output = jl_unbox_int32(result);
    else
        jl_exception_clear();
    JL_GC_POP();
    return output;
}

int native_shutdown(void)
{
    if (state != RUNNING || !pthread_equal(owner, pthread_self()))
        return -1;
    state = FINISHED;
    jl_atexit_hook(0);
    return 0;
}
