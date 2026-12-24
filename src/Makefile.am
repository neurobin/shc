bin_PROGRAMS = shc
shc_SOURCES = shc.c


check-local: shc
	@if command -v python3 >/dev/null 2>&1; then \
		python3 "$(srcdir)/../test/csh.py" ./shc; \
	else echo "SKIP: C shell terminal tests require Python 3"; fi

check: shc
	CC="$(CC)" CPPFLAGS="$(CPPFLAGS)" CFLAGS="$(CFLAGS)" LDFLAGS="$(LDFLAGS)" /bin/bash "$(srcdir)/../test/arg-max.sh"
	$(srcdir)/../test/ttest.sh ./shc

