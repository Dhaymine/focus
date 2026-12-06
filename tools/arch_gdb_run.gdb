# GDB setup for the Arch runtime test. Loaded after tools/arch_gdb_hooks.py:
#   gdb -batch -x arch_gdb_hooks.py -x arch_gdb_run.gdb -ex run -ex 'python focus_dump()' ...
# Observation only: no environment variable, option or feature of the
# application is changed.

set pagination off
set confirm off
set height 0
set width 0
set print thread-events off
set print frame-arguments scalars
set breakpoint pending on
# Keep the address layout the app has when it is not debugged.
set disable-randomization off

# Runtime noise that must not stop the process.
handle SIGPIPE nostop noprint pass
handle SIGUSR1 nostop noprint pass
handle SIGUSR2 nostop noprint pass
handle SIGALRM nostop noprint pass
handle SIGCHLD nostop noprint pass
handle SIGPROF nostop noprint pass
handle SIGURG  nostop noprint pass

# SIGINT is how the harness's `timeout -s INT` ends a healthy run.
handle SIGINT stop print nopass
# The abort of `std::terminate`: stop here, with the stack still intact.
handle SIGABRT stop print pass

# Every C++ exception thrown anywhere in the process. A throw nobody catches
# ends in std::terminate WITHOUT unwinding, so the stack at the abort still
# contains the code that threw. Each throw is logged, then the app continues.
catch throw
commands
  silent
  python focus_throw()
  continue
end
