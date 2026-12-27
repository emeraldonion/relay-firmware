#!/bin/bash
#shellcheck disable=all
# Copyright 2018-2023 Amazon.com, Inc. or its affiliates. All Rights Reserved.
set -e -o pipefail

SOURCE="${BASH_SOURCE[0]}"
# resolve ${SOURCE} until the file is no longer a symlink
SOURCE="$(readlink -e ${SOURCE})"
DIR="$( cd -P "$( dirname ${SOURCE} )" && pwd )"
PACKAGES_PATH=${PACKAGES_PATH:-$DIR}

cd ${DIR}

TPUT="$([ -z "${TERM}" -o "${TERM}" = dumb ] && echo true || echo tput)"

${TPUT} setaf 2
echo "     BUILD  uefi"
${TPUT} sgr0

unset MAKEFLAGS
unset MAKELEVEL

# You can never be too safe. Just set these vars to '' to make sure no unwanted side effects occur
export CONF_PATH=''
export EDK_TOOLS_PATH=''
export WORKSPACE=''

# Enforce some locale options for reproducibility
export LC_ALL=C
export LANG=C
export TZ=UTC

# Disable hash randomisation in Python which otherwise breaks reproducibility
export PYTHONHASHSEED=0

if [ -n "$UEFI_DEBUG" ]; then
	BUILD_TYPE="DEBUG"
else
	BUILD_TYPE="RELEASE"
fi

TOOLCHAIN="GCC"

#
# build uefi in it's special build environment. This should be done last
# since it modifies the build environment
#
build_uefi()
{
	echo "      MAKE  BaseTools"

	# Call make on BaseTools, with added reproducibilty
	make -C BaseTools -j1
	source edksetup.sh

	# Reset some vars after sourcing edksetup.sh for reproducibility
	export EFI_SOURCE=$PWD
	export WORKSPACE=$PWD

	# Add options to enforce determinism
	determinism="-D SORT_COMPONENTS=TRUE -D BUILD_MULTIPLE_THREAD=FALSE -D DISABLE_NEW_DEPRECATED_INTERFACES -D TDX_GUEST_SUPPORTED --no-genfds-multi-thread"

	# Enable/disable featureset
	# Based loosely on https://src.fedoraproject.org/rpms/edk2/blob/f45/f/edk2-build.fedora
	#
	# Key features: Secure Boot enabled, SMM disabled (stateless), PV vars enabled
	# SEV support comes from the platform arguments in the actual build command later
	features="-D NETWORK_HTTP_BOOT_ENABLE=FALSE -D NETWORK_IP6_ENABLE=FALSE -D NETWORK_TLS_ENABLE=FALSE -D NETWORK_ISCSI_ENABLE=FALSE -D NETWORK_ALLOW_HTTP_CONNECTIONS=FALSE -D TPM2_ENABLE=TRUE -D TPM1_ENABLE=FALSE -D CAVIUM_ERRATUM_27456=FALSE -D QEMU_PV_VARS=TRUE -D SECURE_BOOT_ENABLE=TRUE -D BUILD_SHELL=FALSE -D SMM_REQUIRE=FALSE"
	[ -n "$UEFI_DEBUG" ] && features="${features} -D DEBUG_ON_SERIAL_PORT"

	echo "     BUILD  AmdSevX64"
	build \
		-a X64 \
		-t $TOOLCHAIN \
		-b $BUILD_TYPE \
		--hash \
		-p OvmfPkg/AmdSev/AmdSevX64.dsc \
		${features} \
		${determinism}
	cp Build/AmdSev/${BUILD_TYPE}_${TOOLCHAIN}/FV/OVMF.fd firmware.fd
}

build_uefi
