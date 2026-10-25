MODULES := $(sort $(wildcard modules/*))

.PHONY: check lint $(addprefix check-,01 02 03 04 05 06 07 08 09)

check:                ## run every module's checks in order
	@for m in $(MODULES); do bash $$m/check.sh || exit 1; done

check-%:              ## run one module, e.g. make check-04
	bash $(wildcard modules/$*-*)/check.sh

lint:                 ## ShellCheck the scripts and Hadolint the production-style Dockerfiles
	shellcheck -x lib/*.sh modules/*/check.sh modules/*/app/*.sh
	for f in modules/03-images-and-layers/Dockerfile modules/04-container-security/Dockerfile \
	         modules/07-compose/app/Dockerfile modules/08-signals-and-shutdown/app/Dockerfile \
	         modules/09-multi-platform/Dockerfile; do \
	  docker run --rm -i hadolint/hadolint:v2.12.0 < $$f || exit 1; done
