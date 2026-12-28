bin_PROGRAMS = shc
shc_SOURCES = shc.c


check: shc
	CC="$(CC)" CPPFLAGS="$(CPPFLAGS)" CFLAGS="$(CFLAGS)" LDFLAGS="$(LDFLAGS)" /bin/bash "$(srcdir)/../test/arg-max.sh"
	/bin/bash "$(srcdir)/../test/large-script.sh" ./shc
	$(srcdir)/../test/ttest.sh ./shc

