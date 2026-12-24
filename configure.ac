AC_INIT([shc], [4.0.3], [http://github.com/neurobin/shc/issues])
AC_CONFIG_AUX_DIR(config)
#prefix="/usr"
AC_CONFIG_SRCDIR([src/shc.c])


AM_INIT_AUTOMAKE

# Checks for programs.
AC_PROG_CC
AC_PROG_INSTALL

# Checks for libraries.

# Checks for header files.
AC_CHECK_HEADERS([fcntl.h stdlib.h string.h unistd.h])

# Checks for typedefs, structures, and compiler characteristics.
AC_CHECK_MEMBERS([struct stat.st_rdev])

# Checks for library functions.
AC_FUNC_MALLOC
AC_FUNC_MKTIME
AC_FUNC_REALLOC
AC_CHECK_FUNCS([memset putenv strchr strdup strrchr])

# Only the script-size warning needs this query. Do not run target code.
AC_CACHE_CHECK([for sysconf(_SC_ARG_MAX)], [shc_cv_sysconf_arg_max], [
  AC_LINK_IFELSE([AC_LANG_PROGRAM([[#include <unistd.h>]],
    [[return (sysconf)(_SC_ARG_MAX) < 0;]])],
    [shc_cv_sysconf_arg_max=yes], [shc_cv_sysconf_arg_max=no])
])
AS_IF([test "x$shc_cv_sysconf_arg_max" = xyes],
  [AC_DEFINE([HAVE_SYSCONF_ARG_MAX], [1], [Can query _SC_ARG_MAX with sysconf.])],
  [AC_DEFINE([HAVE_SYSCONF_ARG_MAX], [0])])

AC_OUTPUT(Makefile src/Makefile)
