#!/usr/bin/env bats
# shellcheck disable=SC2030,SC2031

#===============================================================================
#
#         USAGE:  bats xspec.bats
#
#   DESCRIPTION:  Unit tests for script bin/xspec.sh
#
#         INPUT:  N/A
#
#        OUTPUT:  Unit tests results
#
#  DEPENDENCIES:  This script requires bats (https://github.com/sstephenson/bats)
#
#        AUTHOR:  Sandro Cirulli, github.com/cirulls
#
#       LICENSE:  MIT License (https://opensource.org/licenses/MIT)
#
#===============================================================================

#
# Setup and teardown
#

setup() {
    # Work directory
    work_dir="${BATS_TEST_TMPDIR}"

    # Full path to the parent directory
    parent_dir_abs=$(
        cd ..
        pwd
    )

    # Set TEST_DIR and xspec.dir within the work directory so that it's cleaned up by teardown
    export TEST_DIR="${work_dir}/output_${RANDOM}"
    export ANT_ARGS="-Dxspec.dir=${TEST_DIR}"

    # Invalidate XMLResolver.org XML Resolver cache
    XMLRESOLVER_PROPERTIES="${work_dir}/xmlresolver.properties"
    echo "cache=${work_dir}/xmlcatalog-cache_${RANDOM}" > "${XMLRESOLVER_PROPERTIES}"
    export XMLRESOLVER_PROPERTIES="file:${XMLRESOLVER_PROPERTIES}"
}

#
# Helper
#

load bats-helper

#
# Usage (CLI)
#

@test "invoking xspec without arguments prints version and usage" {
    myrun ../bin/xspec.sh
    [ "$status" -eq 1 ]
    assert_regex "${lines[2]}" '^XSpec v[1-9][0-9]*\.[0-9]+\.[0-9]+$'
    [ "${lines[4]}" = "Usage: xspec [-t|-q|-s|-p|-c|-j|-catalog file|-processor val|-e|-h] file" ]
}

@test "invoking xspec without arguments prints version and usage even if Saxon environment variables are not defined" {
    unset SAXON_CP
    myrun ../bin/xspec.sh
    [ "$status" -eq 1 ]
    assert_regex "${lines[2]}" '^XSpec v[1-9][0-9]*\.[0-9]+\.[0-9]+$'
    assert_regex "${lines[4]}" '^Usage: xspec '
}

@test "invoking xspec with -h prints version and usage and does so even when it is 11th argument" {
    myrun ../bin/xspec.sh -t -t -t -t -t -t -t -t -t -t -h
    [ "$status" -eq 0 ]
    assert_regex "${lines[0]}" '^XSpec v[1-9][0-9]*\.[0-9]+\.[0-9]+$'
    assert_regex "${lines[2]}" '^Usage: xspec '
}

@test "invoking xspec with unknown option prints version and usage" {
    myrun ../bin/xspec.sh -bogus ../tutorial/escape-for-regex.xspec
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "Error: Unknown option: -bogus" ]
    assert_regex "${lines[2]}" '^XSpec v[1-9][0-9]*\.[0-9]+\.[0-9]+$'
    assert_regex "${lines[4]}" '^Usage: xspec '
}

@test "invoking xspec with extra arguments prints version and usage" {
    myrun ../bin/xspec.sh ../tutorial/escape-for-regex.xspec bogus
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "Error: Extra option: bogus" ]
    assert_regex "${lines[2]}" '^XSpec v[1-9][0-9]*\.[0-9]+\.[0-9]+$'
    assert_regex "${lines[4]}" '^Usage: xspec '
}

#
# Mutually exclusive test types (CLI)
#

@test "invoking xspec with -s and -t prints error message" {
    myrun ../bin/xspec.sh -s -t
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "-s and -t are mutually exclusive" ]
}

@test "invoking xspec with -s and -q prints error message" {
    myrun ../bin/xspec.sh -s -q
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "-s and -q are mutually exclusive" ]
}

@test "invoking xspec with -t and -q prints error message" {
    myrun ../bin/xspec.sh -t -q
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "-t and -q are mutually exclusive" ]
}

@test "invoking xspec with -p and -q prints error message" {
    myrun ../bin/xspec.sh -p -q
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "-p and -q are mutually exclusive" ]
}

@test "invoking xspec with -p and -t prints error message" {
    myrun ../bin/xspec.sh -p -t
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "-p and -t are mutually exclusive" ]
}

@test "invoking xspec with -p and -s prints error message" {
    myrun ../bin/xspec.sh -p -s
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "-p and -s are mutually exclusive" ]
}

#
# XSPEC_HOME
#

@test "XSPEC_HOME" {
    export XSPEC_HOME="${parent_dir_abs}"

    cd "${work_dir}"

    cp "${XSPEC_HOME}/bin/xspec.sh" my-xspec.sh
    chmod +x my-xspec.sh

    myrun ./my-xspec.sh "${XSPEC_HOME}/tutorial/escape-for-regex.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[22]}" = "passed: 5 / pending: 0 / failed: 1 / total: 6" ]
    [ "${lines[23]}" = "Report available at ${TEST_DIR}/escape-for-regex-result.html" ]
}

@test "XSPEC_HOME is not a directory" {
    export XSPEC_HOME="${work_dir}/file ${RANDOM}"
    touch "${XSPEC_HOME}"

    myrun ../bin/xspec.sh ../tutorial/escape-for-regex.xspec
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "ERROR: XSPEC_HOME is not a directory: ${XSPEC_HOME}" ]
}

@test "XSPEC_HOME seems to be corrupted" {
    export XSPEC_HOME="${work_dir}"

    myrun ../bin/xspec.sh ../tutorial/escape-for-regex.xspec
    [ "$status" -eq 1 ]
    [ "${lines[1]}" = "ERROR: XSPEC_HOME seems to be corrupted: ${XSPEC_HOME}" ]
}

@test "cd to bin dir and run CLI from there using implicit XSPEC_HOME #1568" {
    cd ../bin
    myrun ./xspec.sh ../tutorial/escape-for-regex.xspec
    [ "$status" -eq 0 ]
    [ "${lines[22]}" = "passed: 5 / pending: 0 / failed: 1 / total: 6" ]
    [ "${lines[23]}" = "Report available at ${TEST_DIR}/escape-for-regex-result.html" ]
}

#
# SAXON_CP and SAXON_HOME
#

@test "Either SAXON_CP or SAXON_HOME must be set" {
    unset SAXON_CP
    unset SAXON_HOME

    myrun ../bin/xspec.sh ../tutorial/escape-for-regex.xspec
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "Neither SAXON_CP nor SAXON_HOME is set." ]
}

@test "SAXON_CP has precedence over SAXON_HOME" {
    export SAXON_HOME="${work_dir}/empty-saxon-home ${RANDOM}"
    mkdir "${SAXON_HOME}"

    ../bin/xspec.sh ../tutorial/escape-for-regex.xspec
}

@test "SAXON_HOME, if it is used, must contain Saxon jar" {
    unset SAXON_CP
    export SAXON_HOME="${work_dir}/saxon-home-used-but-no-jar ${RANDOM}"
    mkdir "${SAXON_HOME}"

    myrun ../bin/xspec.sh ../tutorial/escape-for-regex.xspec
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "Saxon jar cannot be found in SAXON_HOME: ${SAXON_HOME}" ]
}

#
# Coverage (CLI)
#

@test "invoking xspec -c creates report files" {
    if [ -z "${XSLT_SUPPORTS_COVERAGE}" ]; then
        skip "XSLT_SUPPORTS_COVERAGE is not defined"
    fi

    # Other stderr #204
    export JAVA_TOOL_OPTIONS=-Dfoo

    # Non alphanumeric path #208
    special_chars_dir="${work_dir}/up & down ${RANDOM}"
    mkdir "${special_chars_dir}"

    cp ../tutorial/coverage/demo* "${special_chars_dir}"
    unset TEST_DIR

    ../bin/xspec.sh -c "${special_chars_dir}/demo.xspec"

    unset JAVA_TOOL_OPTIONS

    # XML and HTML report file
    [ -f "${special_chars_dir}/xspec/demo-result.xml" ]
    [ -f "${special_chars_dir}/xspec/demo-result.html" ]

    # Check the coverage trace XML file contents
    myrun java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${special_chars_dir}/xspec/demo-coverage.xml" \
        -xsl:check-coverage-xml.xsl
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "true" ]

    # Coverage report HTML file is created and contains CSS inline #194
    myrun java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${special_chars_dir}/xspec/demo-coverage.html" \
        -xsl:check-html-css.xsl
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "true" ]
}

@test "invoking xspec -c -q prints error message" {
    myrun ../bin/xspec.sh -c -q ../tutorial/xquery-tutorial.xspec
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "Coverage is supported only for XSLT" ]
}

@test "invoking xspec -c -s prints error message" {
    myrun ../bin/xspec.sh -c -s ../tutorial/schematron/demo-01.xspec
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "Coverage is supported only for XSLT" ]
}

@test "invoking xspec -c -p prints error message" {
    myrun ../bin/xspec.sh -c -p ../tutorial/xproc-testing-demo.xspec
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "Coverage is supported only for XSLT" ]
}

#
# CLI without TEST_DIR
#

@test "invoking xspec without TEST_DIR set externally (XSLT)" {
    unset TEST_DIR

    # Use a fresh dir, to make the message line numbers predictable
    # and to avoid a residue of output files
    test_copy="${work_dir}/some-failures ${RANDOM}"
    mkdir "${test_copy}"
    cp some-failures/function.* "${test_copy}"

    # Run
    myrun ../bin/xspec.sh "${test_copy}/function.xspec"

    # By default, failure is not error
    [ "$status" -eq 0 ]

    # Verify message
    assert_regex "${lines[3]}" '^XSpec v[1-9][0-9]*\.[0-9]+\.[0-9]+$'
    [ "${lines[16]}" = "passed: 1 / pending: 0 / failed: 2 / total: 3" ]
    [ "${lines[17]}" = "Report available at ${test_copy}/xspec/function-result.html" ]
    [ "${lines[18]}" = "Done." ]

    # Verify report files
    # * XML report file is created
    # * HTML report file is created
    # * Coverage is disabled by default
    # * JUnit is disabled by default
    myrun ls "${test_copy}/xspec"
    [ "${#lines[@]}" = "3" ]
    [ "${lines[0]}" = "function-compiled.xsl" ]
    [ "${lines[1]}" = "function-result.html" ]
    [ "${lines[2]}" = "function-result.xml" ]

    # HTML report file contains CSS inline #135
    myrun java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${test_copy}/xspec/function-result.html" \
        -xsl:check-html-css.xsl
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "true" ]
}

@test "invoking xspec -c without TEST_DIR set externally" {
    if [ -z "${XSLT_SUPPORTS_COVERAGE}" ]; then
        skip "XSLT_SUPPORTS_COVERAGE is not defined"
    fi

    unset TEST_DIR

    # Use a fresh dir, to make the message line numbers predictable
    # and to avoid a residue of output files
    test_copy="${work_dir}/some-failures ${RANDOM}"
    mkdir "${test_copy}"
    cp some-failures/function.* "${test_copy}"

    # Run
    myrun ../bin/xspec.sh -c "${test_copy}/function.xspec"

    # By default, failure is not error
    [ "$status" -eq 0 ]

    # Verify message
    [ "${lines[19]}" = "passed: 1 / pending: 0 / failed: 2 / total: 3" ]
    [ "${lines[22]}" = "Report available at ${test_copy}/xspec/function-coverage.html" ]
    [ "${lines[23]}" = "Done." ]

    # Verify report files
    # * XML report file is created
    # * HTML report file is created
    # * Coverage XML report is created
    # * Coverage HTML report is created
    # * JUnit is disabled by default
    myrun ls "${test_copy}/xspec"
    [ "${#lines[@]}" = "5" ]
    [ "${lines[0]}" = "function-compiled.xsl" ]
    [ "${lines[1]}" = "function-coverage.html" ]
    [ "${lines[2]}" = "function-coverage.xml" ]
    [ "${lines[3]}" = "function-result.html" ]
    [ "${lines[4]}" = "function-result.xml" ]
}

@test "invoking xspec without TEST_DIR set externally (XQuery)" {
    unset TEST_DIR

    # Use a fresh dir, to make the message line numbers predictable
    # and to avoid a residue of output files
    test_copy="${work_dir}/some-failures ${RANDOM}"
    mkdir "${test_copy}"
    cp some-failures/function.* "${test_copy}"

    # Run
    myrun ../bin/xspec.sh -q "${test_copy}/function.xspec"

    # By default, failure is not error
    [ "$status" -eq 0 ]

    # Verify message
    assert_regex "${lines[3]}" '^XSpec v[1-9][0-9]*\.[0-9]+\.[0-9]+$'
    [ "${lines[9]}" = "passed: 1 / pending: 0 / failed: 2 / total: 3" ]
    [ "${lines[10]}" = "Report available at ${test_copy}/xspec/function-result.html" ]
    [ "${lines[11]}" = "Done." ]

    # Verify report files
    # * XML report file is created
    # * HTML report file is created
    # * JUnit is disabled by default
    myrun ls "${test_copy}/xspec"
    [ "${#lines[@]}" = "3" ]
    [ "${lines[0]}" = "function-compiled.xq" ]
    [ "${lines[1]}" = "function-result.html" ]
    [ "${lines[2]}" = "function-result.xml" ]
}

@test "invoking xspec without TEST_DIR set externally (Schematron)" {
    unset TEST_DIR

    # Use a fresh dir, to make the message line numbers predictable
    # and to avoid a residue of output files
    test_copy="${work_dir}/some-failures ${RANDOM}"
    mkdir "${test_copy}"
    cp some-failures/schematron.* "${test_copy}"

    # Also check that XPROC_PROCESSOR is ignored if test type is not XProc
    export XPROC_PROCESSOR=xmlcalabash

    # Run
    myrun ../bin/xspec.sh -s "${test_copy}/schematron.xspec"

    # By default, failure is not error
    [ "$status" -eq 0 ]

    # Verify message
    # * No Schematron warnings #129 #131
    [ "${lines[5]}" = "Converting Schematron XSpec into XSLT XSpec..." ]
    assert_regex "${lines[8]}" '^XSpec v[1-9][0-9]*\.[0-9]+\.[0-9]+$'
    [ "${lines[21]}" = "passed: 1 / pending: 0 / failed: 2 / total: 3" ]
    [ "${lines[22]}" = "Report available at ${test_copy}/xspec/schematron-result.html" ]
    [ "${lines[23]}" = "Done." ]

    # Verify report files
    # * XML report file is created
    # * HTML report file is created
    # * JUnit is disabled by default
    myrun ls "${test_copy}/xspec"
    [ "${#lines[@]}" = "5" ]
    [ "${lines[0]}" = "schematron-compiled.xsl" ]
    [ "${lines[1]}" = "schematron-result.html" ]
    [ "${lines[2]}" = "schematron-result.xml" ]
    [ "${lines[3]}" = "schematron-sch-preprocessed.xsl" ]
    [ "${lines[4]}" = "schematron-sch-preprocessed.xspec" ]
}

#
# CLI -e with some failures
#

@test "CLI -e with some failures (XSLT)" {
    myrun ../bin/xspec.sh -e some-failures/function.xspec
    [ "$status" -eq 1 ]
    [ "${lines[16]}" = "passed: 1 / pending: 0 / failed: 2 / total: 3" ]
    [ "${lines[17]}" = "Report available at ${TEST_DIR}/function-result.html" ]
    [ "${lines[19]}" = "*** Found a test failure" ]
}

@test "CLI -e with some failures (XQuery)" {
    myrun ../bin/xspec.sh -e -q some-failures/function.xspec
    [ "$status" -ne 0 ]
    [ "${lines[9]}" = "passed: 1 / pending: 0 / failed: 2 / total: 3" ]
    [ "${lines[10]}" = "Report available at ${TEST_DIR}/function-result.html" ]
    [ "${lines[12]}" = "*** Found a test failure" ]
}

@test "CLI -e with some failures (Schematron)" {
    myrun ../bin/xspec.sh -e -s some-failures/schematron.xspec
    [ "$status" -eq 1 ]
    [ "${lines[21]}" = "passed: 1 / pending: 0 / failed: 2 / total: 3" ]
    [ "${lines[22]}" = "Report available at ${TEST_DIR}/schematron-result.html" ]
    [ "${lines[24]}" = "*** Found a test failure" ]
}

@test "CLI -e with some failures (XProc)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    export SAXON_CP="${XMLCALABASH3_JAR}"
    myrun ../bin/xspec.sh -e -p some-failures/step.xspec
    [ "$status" -eq 1 ]
    [ "${lines[16]}" = "passed: 1 / pending: 0 / failed: 2 / total: 3" ]
    [ "${lines[17]}" = "Report available at ${TEST_DIR}/step-result.html" ]
    [ "${lines[19]}" = "*** Found a test failure" ]
}

#
# CLI -e with no failures
#

@test "CLI -e with no failures (XSLT)" {
    myrun ../bin/xspec.sh -e xslt3.xspec
    [ "$status" -eq 0 ]
    [ "${lines[13]}" = "passed: 2 / pending: 0 / failed: 0 / total: 2" ]
    [ "${lines[14]}" = "Report available at ${TEST_DIR}/xslt3-result.html" ]
    [ "${lines[15]}" = "Done." ]
}

@test "CLI -e with no failures (XQuery)" {
    myrun ../bin/xspec.sh -e -q ../tutorial/xquery-tutorial.xspec
    [ "$status" -eq 0 ]
    [ "${lines[9]}" = "passed: 1 / pending: 0 / failed: 0 / total: 1" ]
    [ "${lines[10]}" = "Report available at ${TEST_DIR}/xquery-tutorial-result.html" ]
    [ "${lines[11]}" = "Done." ]
}

@test "CLI -e with no failures (Schematron)" {
    myrun ../bin/xspec.sh -e -s ../tutorial/schematron/demo-01.xspec
    [ "$status" -eq 0 ]
    [ "${lines[21]}" = "passed: 3 / pending: 0 / failed: 0 / total: 3" ]
    [ "${lines[22]}" = "Report available at ${TEST_DIR}/demo-01-result.html" ]
    [ "${lines[23]}" = "Done." ]
}

@test "CLI -e with no failures (XProc)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    export SAXON_CP="${XMLCALABASH3_JAR}"
    myrun ../bin/xspec.sh -e -p xproc/cases/one-input-no-option-one-output.xspec
    [ "$status" -eq 0 ]
    [ "${lines[12]}" = "passed: 1 / pending: 0 / failed: 0 / total: 1" ]
    [ "${lines[13]}" = "Report available at ${TEST_DIR}/one-input-no-option-one-output-result.html" ]
    [ "${lines[14]}" = "Done." ]
}

#
# JUnit (CLI)
#

@test "invoking xspec with -j option generates message with JUnit report location and creates report files" {
    myrun ../bin/xspec.sh -j ../tutorial/escape-for-regex.xspec
    [ "$status" -eq 0 ]
    [ "${lines[25]}" = "Report available at ${TEST_DIR}/escape-for-regex-junit.xml" ]

    # XML report file
    [ -f "${TEST_DIR}/escape-for-regex-result.xml" ]

    # HTML report file
    [ -f "${TEST_DIR}/escape-for-regex-result.html" ]

    # JUnit report file
    [ -f "${TEST_DIR}/escape-for-regex-junit.xml" ]
}

#
# Runtime warning
#

@test "invoking xspec that passes a non xs:boolean does not raise a warning #46" {
    myrun ../bin/xspec.sh issue-46.xspec
    [ "$status" -eq 0 ]
    assert_regex "${lines[7]}" '^Testing with '
}

@test "x:resolve-EQName-ignoring-default-ns() with non-empty prefix does not raise a warning #826" {
    myrun ../bin/xspec.sh issue-826.xspec
    [ "$status" -eq 0 ]
    assert_regex "${lines[7]}" '^Testing with '
}

#
# XProc 3 (Saxon)
#

@test "XProc 3 harness with Saxon (XSLT)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    # HTML report file
    actual_report_dir="${PWD}/end-to-end/cases/actual__/stylesheet"
    mkdir -p "${actual_report_dir}"
    actual_report="${actual_report_dir}/serialize-result.html"

    # Run
    java -jar "${XMLCALABASH3_JAR}" \
        --input:source=end-to-end/cases/serialize.xspec \
        --output:result="file:${actual_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-xslt.xpl

    # Verify HTML report including #72
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_report}" \
        -xsl:end-to-end/processor/html/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/stylesheet/serialize-result.html" \
        NORMALIZE-HTML-DATETIME="2000-01-01T00:00:00Z"

    # Verify that inline CSS uses > instead of &gt;
    myrun grep -F "> h2:first-of-type" "${actual_report}"
    [ "${#lines[@]}" = "1" ]
    [ "${lines[0]}" = "body > h2:first-of-type {" ]
}

@test "XProc 3 harness with Saxon (XQuery)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    # HTML report file
    actual_report_dir="${PWD}/end-to-end/cases/actual__/query"
    mkdir -p "${actual_report_dir}"
    actual_report="${actual_report_dir}/serialize-result.html"

    # Run
    java -jar "${XMLCALABASH3_JAR}" \
        --input:source=end-to-end/cases/serialize.xspec \
        --output:result="file:${actual_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-xquery.xpl

    # Verify HTML report including #72
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_report}" \
        -xsl:end-to-end/processor/html/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/query-saxon/serialize-result.html" \
        NORMALIZE-HTML-DATETIME="2000-01-01T00:00:00Z"

    # Verify that inline CSS uses > instead of &gt;
    myrun grep -F "> h2:first-of-type" "${actual_report}"
    [ "${#lines[@]}" = "1" ]
    [ "${lines[0]}" = "body > h2:first-of-type {" ]

    # Run again (ndw/xmlcalabash1#322)
    java -jar "${XMLCALABASH3_JAR}" \
        --input:source=end-to-end/cases/serialize.xspec \
        --output:result="file:${actual_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-xquery.xpl
}

@test "XProc 3 harness with Saxon (XQuery with special characters in expression #1020)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    myrun java -jar "${XMLCALABASH3_JAR}" \
        --input:source=issue-1020.xspec \
        --output:result="file:${work_dir}/issue-1020-result_${RANDOM}.html" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-xquery.xpl
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" = "8" ]
    [ "${lines[7]}" = "passed: 12 / pending: 0 / failed: 0 / total: 12" ]
}

@test "XProc 3 harness options" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    myrun java -jar "${XMLCALABASH3_JAR}" xproc/run-xproc-cases.xpl cases-dir=harness-cases/

    assert_regex "${output}" $'\n''--- Testing completed with no failures! ---'$'\n'
}

#
# Catalog file URI (XProc 3)
#
#     Test multiple 'catalog' command-line options with URIs (relative and absolute)
#

@test "XProc 3 harness with catalog file URI (XSLT)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    myrun java -jar "${XMLCALABASH3_JAR}" \
        --catalog:"catalog/01/catalog-public.xml" \
        --catalog:"file:${PWD}/catalog/01/catalog-rewriteURI.xml" \
        --catalog:"../catalog.xml" \
        --input:source="${PWD}/catalog/catalog-01_stylesheet.xspec" \
        --output:result="file:${work_dir}/catalog-file-uri-xproc3-xslt-test-result_${RANDOM}.html" \
        ../src/xproc3/run-xslt.xpl

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]}" = "passed: 5 / pending: 0 / failed: 0 / total: 5" ]
}

@test "XProc 3 harness with catalog file URI (XQuery)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    myrun java -jar "${XMLCALABASH3_JAR}" \
        --catalog:"catalog/01/catalog-public.xml" \
        --catalog:"file:${PWD}/catalog/01/catalog-rewriteURI.xml" \
        --catalog:"../catalog.xml" \
        --input:source="${PWD}/catalog/catalog-01_query.xspec" \
        --output:result="file:${work_dir}/catalog-file-uri-xproc3-xquery-test-result_${RANDOM}.html" \
        ../src/xproc3/run-xquery.xpl

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]}" = "passed: 3 / pending: 0 / failed: 0 / total: 3" ]
}

@test "XProc 3 harness with catalog file URI (Schematron)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    myrun java -jar "${XMLCALABASH3_JAR}" \
        --catalog:"catalog/01/catalog-public.xml" \
        --catalog:"file:${PWD}/catalog/01/catalog-rewriteURI.xml" \
        --catalog:"../catalog.xml" \
        --input:source="${PWD}/catalog/catalog-01_schematron.xspec" \
        --output:result="file:${work_dir}/catalog-file-uri-xproc3-schematron-test-result_${RANDOM}.html" \
        ../src/xproc3/run-schematron.xpl

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]}" = "passed: 5 / pending: 0 / failed: 0 / total: 5" ]
}

@test "XProc 3 harness with catalog file URI (Schematron via XQS)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi

    myrun java -cp "${XMLCALABASH3_JAR}:${XMLCALABASH3_DIR}/extra/*:${BASEX_JAR}" \
        com.xmlcalabash.app.Main \
        --configuration:../src/xproc3/schematron-xqs/xmlcalabash3-config.xml \
        --catalog:"catalog/03/catalog-public.xml" \
        --catalog:"file:${PWD}/catalog/03/catalog-rewriteURI.xml" \
        --catalog:"../catalog.xml" \
        --input:source="${PWD}/catalog/catalog-03_schematron-xqs.xspec" \
        --output:result="file:${work_dir}/catalog-file-uri-xproc3-schematron-xqs-test-result_${RANDOM}.html" \
        ../src/xproc3/schematron-xqs/run-schematron-xqs.xpl

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]}" = "passed: 4 / pending: 0 / failed: 0 / total: 4" ]
}

@test "XProc 3 harness with catalog file URI (XProc)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    myrun java -jar "${XMLCALABASH3_JAR}" \
        --catalog:"catalog/01/catalog-public.xml" \
        --catalog:"file:${PWD}/catalog/01/catalog-rewriteURI.xml" \
        --catalog:"../catalog.xml" \
        --input:source="${PWD}/catalog/catalog-01_xproc.xspec" \
        --output:result="file:${work_dir}/catalog-file-uri-xproc3-xproc-test-result_${RANDOM}.html" \
        ../src/xproc3/xproc-testing/run-xproc.xpl

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]}" = "passed: 6 / pending: 0 / failed: 0 / total: 6" ]
}

#
# JUnit (XProc 3 - Saxon (XSLT))
#

@test "XProc 3 harness with Saxon (XSLT) producing JUnit report" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    # HTML report file
    actual_report_dir="${PWD}/end-to-end/cases/actual__/stylesheet"
    mkdir -p "${actual_report_dir}"
    actual_report="${actual_report_dir}/serialize-result.html"
    # JUnit report file
    actual_junit_report="${actual_report_dir}/serialize-junit.xml"

    # Run
    myrun java -jar "${XMLCALABASH3_JAR}" \
        --input:source=end-to-end/cases/serialize.xspec \
        --output:result="file:${actual_report}" \
        --output:junit="file:${actual_junit_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-xslt.xpl \
        junit-enabled=true
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]}" = "Generating JUnit Report..." ]

    # Verify HTML report including #72
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_report}" \
        -xsl:end-to-end/processor/html/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/stylesheet/serialize-result.html" \
        NORMALIZE-HTML-DATETIME="2000-01-01T00:00:00Z"

    # Verify JUnit report
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_junit_report}" \
        -xsl:end-to-end/processor/junit/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/stylesheet/serialize-junit.xml"
}

@test "XProc 3 harness with Saxon (XSLT), using catalog, producing JUnit report" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    # HTML report file
    actual_report_dir="${PWD}/end-to-end/cases/actual__/stylesheet"
    mkdir -p "${actual_report_dir}"
    actual_report="${actual_report_dir}/serialize-result.html"
    # JUnit report file
    actual_junit_report="${actual_report_dir}/serialize-junit.xml"

    # Run
    myrun java -jar "${XMLCALABASH3_JAR}" \
        --input:source=end-to-end/cases/serialize.xspec \
        --output:result="file:${actual_report}" \
        --output:junit="file:${actual_junit_report}" \
        --catalog:../catalog.xml \
        ../src/xproc3/run-xslt.xpl \
        junit-enabled=true
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]}" = "Generating JUnit Report..." ]

    # Verify HTML report including #72
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_report}" \
        -xsl:end-to-end/processor/html/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/stylesheet/serialize-result.html" \
        NORMALIZE-HTML-DATETIME="2000-01-01T00:00:00Z"

    # Verify JUnit report
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_junit_report}" \
        -xsl:end-to-end/processor/junit/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/stylesheet/serialize-junit.xml"
}

@test "XProc 3 harness with Saxon (XSLT), checking no JUnit report" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi
    r=${RANDOM}
    # HTML report file
    actual_report="${work_dir}/serialize-result_${r}.html"
    # JUnit report file
    actual_junit_report="${work_dir}/serialize-junit_${r}.xml"

    myrun java -jar "${XMLCALABASH3_JAR}" \
        --input:source=end-to-end/cases/serialize.xspec \
        --output:result="file:${actual_report}" \
        --output:junit="file:${actual_junit_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-xslt.xpl \
        junit-enabled=false
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 2]}" = "Formatting Report..." ]
    [ -f "${actual_report}" ]
    [ ! -f "${actual_junit_report}" ]
}

#
# JUnit (XProc 3 - Saxon (XQuery))
#

@test "XProc 3 harness with Saxon (XQuery) producing JUnit report" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    # HTML report file
    actual_report_dir="${PWD}/end-to-end/cases/actual__/query"
    mkdir -p "${actual_report_dir}"
    actual_report="${actual_report_dir}/serialize-result.html"
    # JUnit report file
    actual_junit_report="${actual_report_dir}/serialize-junit.xml"

    # Run
    myrun java -jar "${XMLCALABASH3_JAR}" \
        --input:source=end-to-end/cases/serialize.xspec \
        --output:result="file:${actual_report}" \
        --output:junit="file:${actual_junit_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-xquery.xpl \
        junit-enabled=true
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]}" = "Generating JUnit Report..." ]

    # Verify HTML report including #72
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_report}" \
        -xsl:end-to-end/processor/html/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/query-saxon/serialize-result.html" \
        NORMALIZE-HTML-DATETIME="2000-01-01T00:00:00Z"

    # Verify JUnit report
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_junit_report}" \
        -xsl:end-to-end/processor/junit/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/query-saxon/serialize-junit.xml"
}

@test "XProc 3 harness with Saxon (XQuery), checking no JUnit report" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi
    r=${RANDOM}
    # HTML report file
    actual_report="${work_dir}/serialize-result_${r}.html"
    # JUnit report file
    actual_junit_report="${work_dir}/serialize-junit_${r}.xml"

    myrun java -jar "${XMLCALABASH3_JAR}" \
        --input:source=end-to-end/cases/serialize.xspec \
        --output:result="file:${actual_report}" \
        --output:junit="file:${actual_junit_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-xquery.xpl \
        junit-enabled=false
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 2]}" = "Formatting Report..." ]
    [ -f "${actual_report}" ]
    [ ! -f "${actual_junit_report}" ]
}

#
# JUnit (XProc 3 - BaseX (XQuery))
#

@test "XProc 3 harness with BaseX (XQuery) producing JUnit report" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi

    # HTML report file
    actual_report_dir="${PWD}/end-to-end/cases/actual__/query"
    mkdir -p "${actual_report_dir}"
    actual_report="${actual_report_dir}/serialize-result.html"
    # JUnit report file
    actual_junit_report="${actual_report_dir}/serialize-junit.xml"

    # Run
    myrun java -cp "${XMLCALABASH3_JAR}:${XMLCALABASH3_DIR}/extra/*:${BASEX_JAR}" \
        com.xmlcalabash.app.Main \
        --configuration:../src/xproc3/schematron-xqs/xmlcalabash3-config.xml \
        --input:source=end-to-end/cases/serialize.xspec \
        --output:result="file:${actual_report}" \
        --output:junit="file:${actual_junit_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-xquery.xpl \
        junit-enabled=true
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]}" = "Generating JUnit Report..." ]

    # Verify HTML report including #72
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_report}" \
        -xsl:end-to-end/processor/html/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/query-saxon/serialize-result.html" \
        NORMALIZE-HTML-DATETIME="2000-01-01T00:00:00Z"

    # Verify that inline CSS uses > instead of &gt;
    myrun grep -F "> h2:first-of-type" "${actual_report}"
    [ "${#lines[@]}" = "1" ]
    [ "${lines[0]}" = "body > h2:first-of-type {" ]

    # Verify JUnit report
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_junit_report}" \
        -xsl:end-to-end/processor/junit/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/query-saxon/serialize-junit.xml"
}

@test "XProc 3 harness with BaseX (XQuery), checking no JUnit report" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi

    r=${RANDOM}
    # HTML report file
    actual_report="${work_dir}/serialize-result_${r}.html"
    # JUnit report file
    actual_junit_report="${work_dir}/serialize-junit_${r}.xml"

    myrun java -cp "${XMLCALABASH3_JAR}:${XMLCALABASH3_DIR}/extra/*:${BASEX_JAR}" \
        com.xmlcalabash.app.Main \
        --configuration:../src/xproc3/schematron-xqs/xmlcalabash3-config.xml \
        --input:source=end-to-end/cases/serialize.xspec \
        --output:result="file:${actual_report}" \
        --output:junit="file:${actual_junit_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-xquery.xpl \
        junit-enabled=false
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 2]}" = "Formatting Report..." ]
    [ -f "${actual_report}" ]
    [ ! -f "${actual_junit_report}" ]
}

#
# XProc 3 support for Schematron testing using XQS
#

@test "XProc 3 support for Schematron testing using XQS" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi
    if [ -z "${XMLCALABASH3_DIR}" ]; then
        skip "XMLCALABASH3_DIR is not defined"
    fi
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi

    # Run series of tests, and return error messages if anything fails
    myrun java -cp "${XMLCALABASH3_JAR}:${XMLCALABASH3_DIR}/extra/*:${BASEX_JAR}" \
        com.xmlcalabash.app.Main \
        --configuration:../src/xproc3/schematron-xqs/xmlcalabash3-config.xml \
        xqs/run-tests-with-basex.xpl

    assert_regex "${output}" $'\n''--- Testing completed with no failures! ---'$'\n'

    myrun java -cp "${XMLCALABASH3_JAR}:${XMLCALABASH3_DIR}/extra/*:${BASEX_JAR}" \
        com.xmlcalabash.app.Main \
        --configuration:../src/xproc3/schematron-xqs/xmlcalabash3-config.xml \
        xqs/run-tests-with-basex.xpl test-dir=../../tutorial/schematron-xqs/

    assert_regex "${output}" $'\n''--- Testing completed with no failures! ---'$'\n'
}

#
# JUnit (XProc 3 - Schematron with XSLT)
#

@test "XProc 3 harness with SchXslt2 (Schematron) producing JUnit report" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    # HTML report file
    actual_report_dir="${PWD}/end-to-end/cases/actual__/schematron"
    mkdir -p "${actual_report_dir}"
    actual_report="${actual_report_dir}/focus-without-pending-result.html"
    # JUnit report file
    actual_junit_report="${actual_report_dir}/focus-without-pending-junit.xml"

    # Run
    myrun java -jar "${XMLCALABASH3_JAR}" \
        --input:source=end-to-end/cases/focus-without-pending.xspec \
        --output:result="file:${actual_report}" \
        --output:junit="file:${actual_junit_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-schematron.xpl \
        junit-enabled=true
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]}" = "Generating JUnit Report..." ]

    # Verify HTML report including #72
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_report}" \
        -xsl:end-to-end/processor/html/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/schematron/focus-without-pending-result.html" \
        NORMALIZE-HTML-DATETIME="2000-01-01T00:00:00Z"

    # Verify that inline CSS uses > instead of &gt;
    myrun grep -F "> h2:first-of-type" "${actual_report}"
    [ "${#lines[@]}" = "1" ]
    [ "${lines[0]}" = "body > h2:first-of-type {" ]

    # Verify JUnit report
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_junit_report}" \
        -xsl:end-to-end/processor/junit/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/schematron/focus-without-pending-junit.xml"
}

@test "XProc 3 harness with SchXslt2 (Schematron), checking no JUnit report" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    r=${RANDOM}
    # HTML report file
    actual_report="${work_dir}/focus-without-pending-result_${r}.html"
    # JUnit report file
    actual_junit_report="${work_dir}/focus-without-pending-junit_${r}.xml"

    myrun java -jar "${XMLCALABASH3_JAR}" \
        --input:source=end-to-end/cases/focus-without-pending.xspec \
        --output:result="file:${actual_report}" \
        --output:junit="file:${actual_junit_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-schematron.xpl \
        junit-enabled=false
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 2]}" = "Formatting Report..." ]
    [ -f "${actual_report}" ]
    [ ! -f "${actual_junit_report}" ]
}

#
# JUnit (XProc 3 - BaseX (Schematron via XQS))
#

@test "XProc 3 harness with XQS (Schematron) producing JUnit report" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi

    # HTML report file
    actual_report_dir="${PWD}/end-to-end/cases/actual__/schematron"
    mkdir -p "${actual_report_dir}"
    actual_report="${actual_report_dir}/schematron-xqs-demo-01-result.html"
    # JUnit report file
    actual_junit_report="${actual_report_dir}/schematron-xqs-demo-01-junit.xml"

    # Run
    myrun java -cp "${XMLCALABASH3_JAR}:${XMLCALABASH3_DIR}/extra/*:${BASEX_JAR}" \
        com.xmlcalabash.app.Main \
        --configuration:../src/xproc3/schematron-xqs/xmlcalabash3-config.xml \
        --input:source=end-to-end/cases/schematron-xqs-demo-01.xspec \
        --output:result="file:${actual_report}" \
        --output:junit="file:${actual_junit_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/schematron-xqs/run-schematron-xqs.xpl \
        junit-enabled=true
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]}" = "Generating JUnit Report..." ]

    # Verify HTML report including #72
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_report}" \
        -xsl:end-to-end/processor/html/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/schematron/schematron-xqs-demo-01-result.html" \
        NORMALIZE-HTML-DATETIME="2000-01-01T00:00:00Z"

    # Verify that inline CSS uses > instead of &gt;
    myrun grep -F "> h2:first-of-type" "${actual_report}"
    [ "${#lines[@]}" = "1" ]
    [ "${lines[0]}" = "body > h2:first-of-type {" ]

    # Verify JUnit report
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_junit_report}" \
        -xsl:end-to-end/processor/junit/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/schematron/schematron-xqs-demo-01-junit.xml"
}

@test "XProc 3 harness with XQS (Schematron), checking no JUnit report" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi

    r=${RANDOM}
    # HTML report file
    actual_report="${work_dir}/schematron-xqs-demo-01-result_${r}.html"
    # JUnit report file
    actual_junit_report="${work_dir}/schematron-xqs-demo-01-junit_${r}.xml"

    myrun java -cp "${XMLCALABASH3_JAR}:${XMLCALABASH3_DIR}/extra/*:${BASEX_JAR}" \
        com.xmlcalabash.app.Main \
        --configuration:../src/xproc3/schematron-xqs/xmlcalabash3-config.xml \
        --input:source=end-to-end/cases/schematron-xqs-demo-01.xspec \
        --output:result="file:${actual_report}" \
        --output:junit="file:${actual_junit_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/schematron-xqs/run-schematron-xqs.xpl \
        junit-enabled=false
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 2]}" = "Formatting Report..." ]
    [ -f "${actual_report}" ]
    [ ! -f "${actual_junit_report}" ]
}

#
# Test cases for testing XProc steps
#

@test "Passing test cases for testing XProc steps" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi
    # Run series of tests, and return error messages if anything fails
    myrun java -jar "${XMLCALABASH3_JAR}" xproc/run-xproc-cases.xpl

    assert_regex "${output}" $'\n''--- Testing completed with no failures! ---'$'\n'
}

@test "Error cases for testing XProc steps" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi
    # Run series of tests, and indicate if anything does not raise the expected compiler error
    myrun java -jar "${XMLCALABASH3_JAR}" xproc/run-xproc-error-cases.xpl error-phase=compiler

    assert_regex "${output}" $'\n''--- Each test raised the expected error. ---'$'\n'

    # Run series of tests, and indicate if anything does not raise the expected test runner error
    myrun java -jar "${XMLCALABASH3_JAR}" xproc/run-xproc-error-cases.xpl error-phase=runner

    assert_regex "${output}" $'\n''--- Each test raised the expected error. ---'$'\n'
}

#
# JUnit (XProc 3 - XML Calabash (XProc))
#

@test "XProc 3 harness with XProc producing JUnit report" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    # HTML report file
    actual_report_dir="${PWD}/end-to-end/cases/actual__/xproc"
    mkdir -p "${actual_report_dir}"
    actual_report="${actual_report_dir}/tutorial_xproc-testing-demo-result.html"
    # JUnit report file
    actual_junit_report="${actual_report_dir}/tutorial_xproc-testing-demo-junit.xml"

    # Run
    myrun java -jar "${XMLCALABASH3_JAR}" \
        --input:source=end-to-end/cases/tutorial_xproc-testing-demo.xspec \
        --output:result="file:${actual_report}" \
        --output:junit="file:${actual_junit_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/xproc-testing/run-xproc.xpl \
        junit-enabled=true
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]}" = "Generating JUnit Report..." ]

    # Verify HTML report including #72
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_report}" \
        -xsl:end-to-end/processor/html/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/xproc/tutorial_xproc-testing-demo-result.html" \
        NORMALIZE-HTML-DATETIME="2000-01-01T00:00:00Z"

    # Verify that inline CSS uses > instead of &gt;
    myrun grep -F "> h2:first-of-type" "${actual_report}"
    [ "${#lines[@]}" = "1" ]
    [ "${lines[0]}" = "body > h2:first-of-type {" ]

    # Verify JUnit report
    java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${actual_junit_report}" \
        -xsl:end-to-end/processor/junit/compare.xsl \
        EXPECTED-DOC-URI="file:${actual_report_dir}/../../expected/xproc/tutorial_xproc-testing-demo-junit.xml"
}

@test "XProc 3 harness with XProc, checking no JUnit report" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi
    r=${RANDOM}
    # HTML report file
    actual_report="${work_dir}/tutorial_xproc-testing-demo-result_${r}.html"
    # JUnit report file
    actual_junit_report="${work_dir}/tutorial_xproc-testing-demo-junit_${r}.xml"

    myrun java -jar "${XMLCALABASH3_JAR}" \
        --input:source=end-to-end/cases/tutorial_xproc-testing-demo.xspec \
        --output:result="file:${actual_report}" \
        --output:junit="file:${actual_junit_report}" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/xproc-testing/run-xproc.xpl \
        junit-enabled=false
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 2]}" = "Formatting Report..." ]
    [ -f "${actual_report}" ]
    [ ! -f "${actual_junit_report}" ]
}

#
# XML Calabash configuration in tests for XProc
#   In XML Calabash v3.0.27 and later, the configuration takes effect.
#   XML Calabash v3.0.25 (Oxygen 28.0) does not support passing in the
#   configuration file, but the line numbering default in that version
#   has the same effect, so the test case passes for a different reason.
#

@test "XML Calabash configuration for testing XProc (CLI)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    r=${RANDOM}
    # Test with a space in file name
    export XMLCALABASH_CONFIG="file:${work_dir}/xml%20calabash%20config${r}.xml"
    cp xproc/cases/xmlcalabash-config-example.xml "${work_dir}/xml calabash config${r}.xml"

    export SAXON_CP="${XMLCALABASH3_JAR}"
    myrun ../bin/xspec.sh -p xproc/cases/validation-with-or-without-line-numbers.xspec
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 3]}" = "passed: 0 / pending: 0 / failed: 1 / total: 1" ]
}

@test "XML Calabash configuration for testing XProc (Ant)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    myrun ant \
        -buildfile ../build.xml \
        -lib "${XMLCALABASH3_JAR}" \
        -Dxspec.xmlcalabash.classpath="${XMLCALABASH3_JAR}" \
        -Dxspec.xmlcalabash.config="${PWD}/xproc/cases/xmlcalabash-config-example.xml" \
        -Dtest.type=p \
        -Dxspec.fail=false \
        -Dxspec.xml="${PWD}/xproc/cases/validation-with-or-without-line-numbers.xspec"

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 14]}" = "     [xslt] passed: 0 / pending: 0 / failed: 1 / total: 1" ]
}

#
# XPROC_PROCESSOR and -processor in tests for XProc
#   XML Calabash is the default. Cases that use MorganaXProc-III
#   are in morganaxproc.bats and collection-morganaxproc.xml.
#

@test "XPROC_PROCESSOR set to xmlcalabash uses XML Calabash (CLI)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    export SAXON_CP="${XMLCALABASH3_JAR}"
    export XPROC_PROCESSOR=xmlcalabash
    myrun ../bin/xspec.sh -p xproc/cases/one-input-no-option-one-output.xspec
    [ "$status" -eq 0 ]
    assert_regex "${lines[7]}" '^Testing with .* and XML Calabash '
}

@test "-processor takes precedence over XPROC_PROCESSOR (CLI)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    export SAXON_CP="${XMLCALABASH3_JAR}"
    export XPROC_PROCESSOR=morganaxproc
    # Also check that MORGANAXPROC_CONFIG is ignored if processor in effect is not MorganaXProc
    export MORGANAXPROC_CONFIG=nonexistent-file.xml
    myrun ../bin/xspec.sh -p -processor xmlcalabash xproc/cases/one-input-no-option-one-output.xspec
    [ "$status" -eq 0 ]
    assert_regex "${lines[7]}" '^Testing with .* and XML Calabash '
}

@test "-processor value must be xmlcalabash or morganaxproc (CLI)" {
    MSG="The value of the -processor option must be xmlcalabash or morganaxproc for XProc, but value is basex"

    myrun ../bin/xspec.sh -processor basex -p mytest.xspec
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "${MSG}" ]

    export XPROC_PROCESSOR=basex
    myrun ../bin/xspec.sh -p mytest.xspec
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "${MSG}" ]
}

@test "-processor supported only in tests for XProc or xquery (CLI)" {
    # Case name uses xquery, not XQuery, because "basex" test environment doesn't need this case
    MSG="-processor option is not supported for this test type"

    myrun ../bin/xspec.sh -processor xmlcalabash -t mytest.xspec
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "${MSG}" ]

    myrun ../bin/xspec.sh -processor xmlcalabash -s mytest.xspec
    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "${MSG}" ]
}

#
# xspec.xproc.processor in tests for XProc (Ant)
#   XML Calabash is the default. Cases that use MorganaXProc-III
#   are in morganaxproc.bats and collection-morganaxproc.xml.
#

@test "xspec.xproc.processor set to xmlcalabash uses XML Calabash (Ant)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    myrun ant \
        -buildfile ../build.xml \
        -lib "${XMLCALABASH3_JAR}" \
        -Dxspec.xmlcalabash.classpath="${XMLCALABASH3_JAR}" \
        -Dtest.type=p \
        -Dxspec.xml="${PWD}/xproc/cases/one-input-no-option-one-output.xspec"
    [ "$status" -eq 0 ]
    assert_regex "${output}" $'\n''     \[java\] Testing with .* and XML Calabash '
}

@test "xspec.xproc.processor value must be xmlcalabash or morganaxproc (Ant)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    myrun ant \
        -buildfile ../build.xml \
        -lib "${XMLCALABASH3_JAR}" \
        -Dxspec.xmlcalabash.classpath="${XMLCALABASH3_JAR}" \
        -Dxspec.xproc.processor=bogus \
        -Dtest.type=p \
        -Dxspec.xml="${PWD}/xproc/cases/one-input-no-option-one-output.xspec"
    [ "$status" -eq 1 ]
    assert_regex "${lines[${#lines[@]} - 3]}" ".+ Invalid xspec\.xproc\.processor: 'bogus'. Use 'xmlcalabash' or 'morganaxproc'."
}

#
# Test with XQuery processor set in argument or property (XQuery)
# Runs with BaseX when testing environment is basex.
#

@test "CLI with -processor (XQuery)" {
    export XQP_FROM_TEST_ENV=${XQUERY_PROCESSOR}
    export XQUERY_PROCESSOR=lower-precedence-than-processor

    myrun ../bin/xspec.sh -q -processor "${XQP_FROM_TEST_ENV}" "xquery-processor/${XQP_FROM_TEST_ENV}.xspec"

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 3]}" = "passed: 1 / pending: 0 / failed: 0 / total: 1" ]

    # Not checking list of files. The "invoking xspec without TEST_DIR set externally (XQuery)"
    # test case does that and picks up XQUERY_PROCESSOR from test environment.
}

@test "Ant with xspec.xquery.processor (XQuery)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=q \
        -Dxspec.xquery.processor="${XQUERY_PROCESSOR}" \
        -Dxspec.basex.classpath="${BASEX_JAR}" \
        -Dxspec.xml="${PWD}/xquery-processor/${XQUERY_PROCESSOR}.xspec"

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 1 / pending: 0 / failed: 0 / total: 1" ]

    # Default set of files
    myrun env LC_ALL=C ls "${TEST_DIR}"
    [ "${#lines[@]}" = "4" ]
    [ "${lines[0]}" = "${XQUERY_PROCESSOR}-compiled.xq" ]
    [ "${lines[1]}" = "${XQUERY_PROCESSOR}-result.html" ]
    [ "${lines[2]}" = "${XQUERY_PROCESSOR}-result.xml" ]
    [ "${lines[3]}" = "${XQUERY_PROCESSOR}_xml-to-properties.xml" ]
}

#
# BASEX_CUSTOM_OPTIONS (XQuery with BaseX)
# Ant with basex.custom.options and basex.jvm is tested by run-xspec-tests-ant.cmd
#

@test "CLI with BASEX_CUSTOM_OPTIONS (XQuery with BaseX)" {
    if [ -z "${XQUERY_PROCESSOR_IS_BASEX}" ]; then
        skip "XQUERY_PROCESSOR_IS_BASEX is not defined"
    fi

    export BASEX_CUSTOM_OPTIONS="-bQ{x-urn:test:xspec-global-override}external-value_vs_global-variable=override -bQ{x-urn:test:xspec-global-override}empty-external-value_vs_global-variable= -bQ{x-urn:test:xspec-global-override}non-external-value_vs_global-variable=override"
    myrun ../bin/xspec.sh -q -processor basex global-override-query.xspec

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 3]}" = "passed: 3 / pending: 0 / failed: 0 / total: 3" ]
}

@test "CLI with org.basex.DBPATH (XQuery with BaseX)" {
    if [ -z "${XQUERY_PROCESSOR_IS_BASEX}" ]; then
        skip "XQUERY_PROCESSOR_IS_BASEX is not defined"
    fi

    # Make a fresh dir for databases, which BaseX wants to be writable
    db_dir="${work_dir}/basex-db-${RANDOM}"
    mkdir "${db_dir}"

    export BASEX_JVM="-Dorg.basex.DBPATH=${db_dir}"
    export BASEX_CUSTOM_OPTIONS="-c\"CREATE DB new-db ${PWD}/document.xml\" -q\"file:copy('${PWD}/basex-db-testing/data/one-file','${db_dir}')\""

    myrun ../bin/xspec.sh -q -processor basex basex-database-access.xspec

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 3]}" = "passed: 3 / pending: 0 / failed: 0 / total: 3" ]
}

#
# BaseX configuration file (XQuery with BaseX)
#

@test "CLI with .basex configuration file (XQuery with BaseX)" {
    if [ -z "${XQUERY_PROCESSOR_IS_BASEX}" ]; then
        skip "XQUERY_PROCESSOR_IS_BASEX is not defined"
    fi

    # Create .basex configuration file
    config_dir="${work_dir}/basex-home-${RANDOM}"
    mkdir "${config_dir}"
    echo DBPATH = "${PWD}/basex-db-testing/data" > "${config_dir}/.basex"

    # Point org.basex.path to configuration file location
    export BASEX_JVM="-Dorg.basex.path=${config_dir}"

    myrun ../bin/xspec.sh -q -processor basex basex-config-testing/basex-config-file.xspec

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 3]}" = "passed: 1 / pending: 0 / failed: 0 / total: 1" ]
}

@test "Ant with .basex configuration file (XQuery with BaseX)" {
    if [ -z "${XQUERY_PROCESSOR_IS_BASEX}" ]; then
        skip "XQUERY_PROCESSOR_IS_BASEX is not defined"
    fi

    # Create .basex configuration file
    config_dir="${work_dir}/basex-home-${RANDOM}"
    mkdir "${config_dir}"
    echo DBPATH = "${PWD}/basex-db-testing/data" > "${config_dir}/.basex"
    config_dir_quoted="\"${config_dir}\""

    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=q \
        -Dxspec.xquery.processor="${XQUERY_PROCESSOR}" \
        -Dxspec.basex.classpath="${BASEX_JAR}" \
        -Dbasex.jvm="-Dorg.basex.path=${config_dir_quoted}" \
        -Dxspec.xml="${PWD}/basex-config-testing/basex-config-file.xspec"

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 1 / pending: 0 / failed: 0 / total: 1" ]
}

#
# Test with XQuery processor not set (XQuery with Saxon)
# "Ant with no xspec.xquery.processor (XQuery with Saxon)" is tested by run-xspec-tests-ant.cmd
#

@test "CLI with no processor value (XQuery with Saxon)" {
    unset XQUERY_PROCESSOR
    myrun ../bin/xspec.sh -q transform.xspec

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 3]}" = "passed: 1 / pending: 0 / failed: 0 / total: 1" ]
}

#
# CLI - Test with XQUERY_PROCESSOR set
#   CLI ignoring XQUERY_PROCESSOR for languages other than XQuery is tested by
#   test cases that see XQUERY_PROCESSOR coming from testing environment, such as
#   "invoking xspec without TEST_DIR set externally (Schematron)".
#

@test "CLI with XQUERY_PROCESSOR (XQuery)" {
    # XQUERY_PROCESSOR comes from testing environment
    myrun ../bin/xspec.sh -q "xquery-processor/${XQUERY_PROCESSOR}.xspec"

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 3]}" = "passed: 1 / pending: 0 / failed: 0 / total: 1" ]
}

#
# Error Tests - XQuery with invalid 'processor' value
#

@test "CLI with -processor bogus (xquery)" {
    # Case name uses xquery, not XQuery, because "basex" test environment doesn't need this case
    myrun ../bin/xspec.sh -q -processor bogus ../tutorial/xquery-tutorial.xspec

    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "The value of the -processor option must be saxon or basex for XQuery, but value is bogus" ]
}

@test "Ant with xspec.xquery.processor bogus (XQuery)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=q \
        -Dxspec.xquery.processor="bogus" \
        -Dxspec.xml="${PWD}/../tutorial/xquery-tutorial.xspec"

    [ "$status" -eq 1 ]
    assert_regex "${lines[${#lines[@]} - 3]}" ".*Invalid xspec\.xquery\.processor: 'bogus'\. Use 'saxon' or 'basex'\."
}

#
# Error Tests - 'processor' not allowed for the test type (value of file name and processor are not used)
#   (For XProc test type with wrong -processor value, see the
#   "-processor value must be xmlcalabash or morganaxproc for XProc (CLI)" test case.)
#

@test "CLI with -processor for default test type (XSLT)" {
    myrun ../bin/xspec.sh -processor saxon ../tutorial/escape-for-regex.xspec

    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "-processor option is not supported for this test type" ]
}

@test "CLI with -processor for wrong test type (XSLT)" {
    myrun ../bin/xspec.sh -t -processor saxon ../tutorial/escape-for-regex.xspec

    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "-processor option is not supported for this test type" ]
}

@test "CLI with -processor for wrong test type (Schematron)" {
    myrun ../bin/xspec.sh -s -processor saxon ../tutorial/schematron/demo-03.xspec

    [ "$status" -eq 1 ]
    [ "${lines[0]}" = "-processor option is not supported for this test type" ]
}

@test "CLI with BaseX processor but BASEX_JAR not defined" {
    unset BASEX_JAR
    myrun ../bin/xspec.sh -q -processor basex ../tutorial/xquery-tutorial.xspec

    [ "$status" -eq 1 ]
    [ "${lines[1]}" = "*** Executing test for XQuery with BaseX requires BASEX_JAR to be defined" ]
}

@test "Ant with xspec.xquery.processor for default test type (XSLT)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dxspec.xquery.processor="saxon" \
        -Dxspec.xml="${PWD}/../tutorial/escape-for-regex.xspec"

    [ "$status" -eq 1 ]
    assert_regex "${lines[${#lines[@]} - 3]}" ".*xspec\.xquery\.processor is supported only with test\.type of 'q'"
}

@test "Ant with xspec.xquery.processor for wrong test type (XSLT)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=t \
        -Dxspec.xquery.processor="saxon" \
        -Dxspec.xml="${PWD}/../tutorial/escape-for-regex.xspec"

    [ "$status" -eq 1 ]
    assert_regex "${lines[${#lines[@]} - 3]}" ".*xspec\.xquery\.processor is supported only with test\.type of 'q'"
}

@test "Ant with xspec.xquery.processor for wrong test type (Schematron)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=s \
        -Dxspec.xquery.processor="saxon" \
        -Dxspec.xml="${PWD}/../tutorial/schematron-xqs/demo-03.xspec"

    [ "$status" -eq 1 ]
    assert_regex "${lines[${#lines[@]} - 3]}" ".*xspec\.xquery\.processor is supported only with test\.type of 'q'"
}

@test "Ant with xspec.xquery.processor for wrong test type (XProc)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=p \
        -Dxspec.xquery.processor="saxon" \
        -Dxspec.xmlcalabash.classpath="${XMLCALABASH3_JAR}" \
        -Dxspec.xml="${PWD}/../tutorial/xproc/xproc-testing-demo.xspec"

    [ "$status" -eq 1 ]
    assert_regex "${lines[${#lines[@]} - 3]}" ".*xspec\.xquery\.processor is supported only with test\.type of 'q'"
}

#
# Path containing special chars (CLI)
#

@test "invoking xspec with path containing special chars (#84 #119 #202 #716) runs and loads doc (#610) successfully and generates HTML report file (XSLT)" {
    special_chars_dir="${work_dir}/some'path (84) here & there ${RANDOM}"
    mkdir "${special_chars_dir}"
    cp mirror.xsl "${special_chars_dir}"
    cp node-selection.* "${special_chars_dir}"

    unset TEST_DIR
    expected_report="${special_chars_dir}/xspec/node-selection-result.html"

    myrun ../bin/xspec.sh "${special_chars_dir}/node-selection.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[29]}" = "Report available at ${expected_report}" ]
    [ -f "${expected_report}" ]
}

@test "invoking xspec with path containing special chars (#84 #119 #202 #716) runs and loads doc (#610) successfully and generates HTML report file (XQuery)" {
    special_chars_dir="${work_dir}/some'path (84) here & there ${RANDOM}"
    mkdir "${special_chars_dir}"
    cp mirror.xqm "${special_chars_dir}"
    cp node-selection.* "${special_chars_dir}"

    unset TEST_DIR
    expected_report="${special_chars_dir}/xspec/node-selection-result.html"

    myrun ../bin/xspec.sh -q "${special_chars_dir}/node-selection.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[10]}" = "Report available at ${expected_report}" ]
    [ -f "${expected_report}" ]
}

@test "invoking xspec with path containing special chars (#84 #119 #202 #716) runs and loads doc (#610) successfully and generates HTML report file (Schematron)" {
    special_chars_dir="${work_dir}/some'path (84) here & there ${RANDOM}"
    mkdir "${special_chars_dir}"
    cp ../tutorial/schematron/demo-03* "${special_chars_dir}"

    unset TEST_DIR
    expected_report="${special_chars_dir}/xspec/demo-03-result.html"

    myrun ../bin/xspec.sh -s "${special_chars_dir}/demo-03.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[37]}" = "Report available at ${expected_report}" ]
    [ -f "${expected_report}" ]
}

#
# Schematron XSLT provided externally
#
#     Ant is tested by run-xspec-tests-ant.sh
#

@test "invoking xspec with Schematron XSLT provided externally uses provided XSLT for Schematron compile (CLI)" {
    export SCHXSLT2_TRANSPILER="schematron/schematron-param-001-step3.xsl"

    myrun ../bin/xspec.sh -s schematron-param-001.xspec
    [ "$status" -eq 0 ]
    [ "${lines[24]}" = "passed: 8 / pending: 0 / failed: 0 / total: 8" ]
}

@test "invoking xspec with Schematron XSLT provided externally uses provided XSLT for Schematron compile (XProc)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    # Running schematron with xslt using xml-calabash
    myrun java -jar "${XMLCALABASH3_JAR}" \
        --input:source=schematron-param-001.xspec \
        --output:result="file:${TEST_DIR}/schematron-param-001-result.html" \
        ../src/xproc3/run-schematron.xpl \
        xspec-home="file:${parent_dir_abs}/" \
        schxslt2-transpiler=../../test/schematron/schematron-param-001-step3.xsl

    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]}" = "passed: 8 / pending: 0 / failed: 0 / total: 8" ]
}

#
# Schematron running with XQS (CLI)
#

@test "invoking xspec with -s where schema being tested requires XQS (CLI)" {
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi
    unset XQS_HOME_URI
    myrun ../bin/xspec.sh -s xqs/phases-xqs.xspec
    [ "$status" -eq 0 ]
    [ "${lines[3]}" = "Converting Schematron XSpec into XQuery XSpec..." ]
    [ "${lines[12]}" = "passed: 2 / pending: 0 / failed: 0 / total: 2" ]

    unset BASEX_JAR
    myrun ../bin/xspec.sh -s xqs/phases-xqs.xspec
    [ "$status" -eq 1 ]
    assert_regex "${lines[${#lines[@]} - 1]}" '.+Executing test for Schematron with XQS requires BASEX_JAR to be defined'
}

@test "invoking xspec with -s where schema being tested requires XQS and XQS_HOME_URI is set (CLI)" {
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi
    export XQS_HOME_URI="file:${parent_dir_abs}/lib/XQS/"
    myrun ../bin/xspec.sh -s xqs/phases-xqs.xspec
    [ "$status" -eq 0 ]
    [ "${lines[3]}" = "Converting Schematron XSpec into XQuery XSpec..." ]
    [ "${lines[12]}" = "passed: 2 / pending: 0 / failed: 0 / total: 2" ]
}

#
# CLI with TEST_DIR
#

@test "invoking xspec with TEST_DIR creates files in TEST_DIR (XSLT)" {
    # Use a fresh dir, to make the message line numbers predictable
    # and to avoid a residue of output files
    tutorial_copy="${work_dir}/tutorial ${RANDOM}"
    mkdir "${tutorial_copy}"
    cp ../tutorial/escape-for-regex.* "${tutorial_copy}"

    # Run with absolute TEST_DIR
    myrun ../bin/xspec.sh "${tutorial_copy}/escape-for-regex.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[23]}" = "Report available at ${TEST_DIR}/escape-for-regex-result.html" ]

    # Verify files in specified TEST_DIR
    myrun ls "${TEST_DIR}"
    [ "${#lines[@]}" = "3" ]
    [ "${lines[0]}" = "escape-for-regex-compiled.xsl" ]
    [ "${lines[1]}" = "escape-for-regex-result.html" ]
    [ "${lines[2]}" = "escape-for-regex-result.xml" ]

    # Default output dir should not be created
    assert_leaf_dir_not_exist "${tutorial_copy}/xspec"

    # Run with relative TEST_DIR
    cd "${work_dir}"
    export TEST_DIR="relative-test-dir ${RANDOM}"
    myrun "${parent_dir_abs}/bin/xspec.sh" "${tutorial_copy}/escape-for-regex.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[23]}" = "Report available at ${TEST_DIR}/escape-for-regex-result.html" ]

    # Verify files in specified TEST_DIR
    myrun ls "${TEST_DIR}"
    [ "${#lines[@]}" = "3" ]
    [ "${lines[0]}" = "escape-for-regex-compiled.xsl" ]
    [ "${lines[1]}" = "escape-for-regex-result.html" ]
    [ "${lines[2]}" = "escape-for-regex-result.xml" ]
}

@test "invoking xspec -c with TEST_DIR creates files in TEST_DIR" {
    if [ -z "${XSLT_SUPPORTS_COVERAGE}" ]; then
        skip "XSLT_SUPPORTS_COVERAGE is not defined"
    fi

    # Use a fresh dir, to make the message line numbers predictable
    # and to avoid a residue of output files
    tutorial_copy="${work_dir}/tutorial ${RANDOM}"
    mkdir "${tutorial_copy}"
    cp ../tutorial/coverage/demo* "${tutorial_copy}"

    # Run with absolute TEST_DIR
    myrun ../bin/xspec.sh -c "${tutorial_copy}/demo.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[18]}" = "Report available at ${TEST_DIR}/demo-coverage.html" ]

    # Verify files in specified TEST_DIR
    myrun ls "${TEST_DIR}"
    [ "${#lines[@]}" = "5" ]
    [ "${lines[0]}" = "demo-compiled.xsl" ]
    [ "${lines[1]}" = "demo-coverage.html" ]
    [ "${lines[2]}" = "demo-coverage.xml" ]
    [ "${lines[3]}" = "demo-result.html" ]
    [ "${lines[4]}" = "demo-result.xml" ]

    # Default output dir should not be created
    assert_leaf_dir_not_exist "${tutorial_copy}/xspec"

    # Run with relative TEST_DIR
    cd "${work_dir}"
    export TEST_DIR="relative-test-dir ${RANDOM}"
    myrun "${parent_dir_abs}/bin/xspec.sh" -c "${tutorial_copy}/demo.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[18]}" = "Report available at ${TEST_DIR}/demo-coverage.html" ]

    # Verify files in specified TEST_DIR
    myrun ls "${TEST_DIR}"
    [ "${#lines[@]}" = "5" ]
    [ "${lines[0]}" = "demo-compiled.xsl" ]
    [ "${lines[1]}" = "demo-coverage.html" ]
    [ "${lines[2]}" = "demo-coverage.xml" ]
    [ "${lines[3]}" = "demo-result.html" ]
    [ "${lines[4]}" = "demo-result.xml" ]
}

@test "invoking xspec with TEST_DIR creates files in TEST_DIR (XQuery)" {
    # Use a fresh dir, to make the message line numbers predictable
    # and to avoid a residue of output files
    tutorial_copy="${work_dir}/tutorial ${RANDOM}"
    mkdir "${tutorial_copy}"
    cp ../tutorial/xquery-tutorial.* "${tutorial_copy}"

    # Run with absolute TEST_DIR
    myrun ../bin/xspec.sh -q "${tutorial_copy}/xquery-tutorial.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[10]}" = "Report available at ${TEST_DIR}/xquery-tutorial-result.html" ]

    # Verify files in specified TEST_DIR
    myrun ls "${TEST_DIR}"
    [ "${#lines[@]}" = "3" ]
    [ "${lines[0]}" = "xquery-tutorial-compiled.xq" ]
    [ "${lines[1]}" = "xquery-tutorial-result.html" ]
    [ "${lines[2]}" = "xquery-tutorial-result.xml" ]

    # Default output dir should not be created
    assert_leaf_dir_not_exist "${tutorial_copy}/xspec"

    # Run with relative TEST_DIR
    cd "${work_dir}"
    export TEST_DIR="relative-test-dir ${RANDOM}"
    myrun "${parent_dir_abs}/bin/xspec.sh" -q "${tutorial_copy}/xquery-tutorial.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[10]}" = "Report available at ${TEST_DIR}/xquery-tutorial-result.html" ]

    # Verify files in specified TEST_DIR
    myrun ls "${TEST_DIR}"
    [ "${#lines[@]}" = "3" ]
    [ "${lines[0]}" = "xquery-tutorial-compiled.xq" ]
    [ "${lines[1]}" = "xquery-tutorial-result.html" ]
    [ "${lines[2]}" = "xquery-tutorial-result.xml" ]
}

@test "invoking xspec with TEST_DIR creates files in TEST_DIR (Schematron)" {
    # Test with x:context[node()] #322

    # Use a fresh dir, to make the message line numbers predictable
    # and to avoid a residue of output files
    tutorial_copy="${work_dir}/tutorial ${RANDOM}"
    mkdir "${tutorial_copy}"
    cp ../tutorial/schematron/demo-03* "${tutorial_copy}"

    # Run with absolute TEST_DIR
    myrun ../bin/xspec.sh -s "${tutorial_copy}/demo-03.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[37]}" = "Report available at ${TEST_DIR}/demo-03-result.html" ]

    # Verify files in specified TEST_DIR
    myrun ls "${TEST_DIR}"
    [ "${#lines[@]}" = "5" ]
    [ "${lines[0]}" = "demo-03-compiled.xsl" ]
    [ "${lines[1]}" = "demo-03-result.html" ]
    [ "${lines[2]}" = "demo-03-result.xml" ]
    [ "${lines[3]}" = "demo-03-sch-preprocessed.xsl" ]
    [ "${lines[4]}" = "demo-03-sch-preprocessed.xspec" ]

    # Default output dir should not be created
    assert_leaf_dir_not_exist "${tutorial_copy}/xspec"

    # Run with relative TEST_DIR
    cd "${work_dir}"
    export TEST_DIR="relative-test-dir ${RANDOM}"
    myrun "${parent_dir_abs}/bin/xspec.sh" -s "${tutorial_copy}/demo-03.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[37]}" = "Report available at ${TEST_DIR}/demo-03-result.html" ]

    # Verify files in specified TEST_DIR
    myrun ls "${TEST_DIR}"
    [ "${#lines[@]}" = "5" ]
    [ "${lines[0]}" = "demo-03-compiled.xsl" ]
    [ "${lines[1]}" = "demo-03-result.html" ]
    [ "${lines[2]}" = "demo-03-result.xml" ]
    [ "${lines[3]}" = "demo-03-sch-preprocessed.xsl" ]
    [ "${lines[4]}" = "demo-03-sch-preprocessed.xspec" ]
}

#
# XProc (BaseX)
#

@test "BaseX with no-prefix.xspec" {
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    myrun java -cp "${XMLCALABASH3_JAR}:${XMLCALABASH3_DIR}/extra/*:${BASEX_JAR}" \
        com.xmlcalabash.app.Main \
        --configuration:../src/xproc3/schematron-xqs/xmlcalabash3-config.xml \
        --input:source=no-prefix.xspec \
        --output:result="file:${work_dir}/no-prefix-result_${RANDOM}.html" \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-xquery.xpl
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" = "8" ]
    assert_regex "${lines[7]}" 'passed: 10 / pending: 0 / failed: 0 / total: 10'
}

#
# Ant with minimum properties
#

@test "Ant with minimum properties (XSLT)" {
    # Unset any preset args
    unset ANT_ARGS

    # Use a fresh dir, to avoid a residue of default output dir
    tutorial_copy="${work_dir}/tutorial ${RANDOM}"
    mkdir "${tutorial_copy}"
    cp ../tutorial/escape-for-regex.* "${tutorial_copy}"

    # Run
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dxspec.xml="${tutorial_copy}/escape-for-regex.xspec"

    # Default xspec.fail is true
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 5 / pending: 0 / failed: 1 / total: 6'$'\n'
    [ "${lines[${#lines[@]} - 4]}" = "BUILD FAILED" ]

    # Verify default output dir
    # * Default clean.output.dir is false
    # * Default xspec.coverage.enabled is false
    # * Default xspec.junit.enabled is false
    myrun env LC_ALL=C ls "${tutorial_copy}/xspec"
    [ "${#lines[@]}" = "4" ]
    [ "${lines[0]}" = "escape-for-regex-compiled.xsl" ]
    [ "${lines[1]}" = "escape-for-regex-result.html" ]
    [ "${lines[2]}" = "escape-for-regex-result.xml" ]
    [ "${lines[3]}" = "escape-for-regex_xml-to-properties.xml" ]

    # HTML report file contains CSS inline
    myrun java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${tutorial_copy}/xspec/escape-for-regex-result.html" \
        -xsl:check-html-css.xsl
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "true" ]
}

@test "Ant with minimum properties (XQuery)" {
    # Unset any preset args
    unset ANT_ARGS

    # Use a fresh dir, to avoid a residue of default output dir
    tutorial_copy="${work_dir}/tutorial ${RANDOM}"
    mkdir "${tutorial_copy}"
    cp ../tutorial/xquery-tutorial.* "${tutorial_copy}"

    # Run
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=q \
        -Dxspec.xml="${tutorial_copy}/xquery-tutorial.xspec"
    [ "$status" -eq 0 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 1 / pending: 0 / failed: 0 / total: 1'$'\n'
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]

    # Verify default output dir
    # * Default clean.output.dir is false
    # * Default xspec.junit.enabled is false
    myrun env LC_ALL=C ls "${tutorial_copy}/xspec"
    [ "${#lines[@]}" = "4" ]
    [ "${lines[0]}" = "xquery-tutorial-compiled.xq" ]
    [ "${lines[1]}" = "xquery-tutorial-result.html" ]
    [ "${lines[2]}" = "xquery-tutorial-result.xml" ]
    [ "${lines[3]}" = "xquery-tutorial_xml-to-properties.xml" ]
}

@test "Ant with minimum properties (Schematron)" {
    # Unset any preset args
    unset ANT_ARGS

    # Use a fresh dir, to avoid a residue of default output dir
    tutorial_copy="${work_dir}/tutorial ${RANDOM}"
    mkdir "${tutorial_copy}"
    cp ../tutorial/schematron/demo-03* "${tutorial_copy}"

    # Run
    # * Should work without phase #168
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=s \
        -Dxspec.xml="${tutorial_copy}/demo-03.xspec"
    [ "$status" -eq 0 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 10 / pending: 1 / failed: 0 / total: 11'$'\n'
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]

    # Verify default output dir
    # * Default clean.output.dir is false
    # * Default xspec.junit.enabled is false
    myrun env LC_ALL=C ls "${tutorial_copy}/xspec"
    [ "${#lines[@]}" = "7" ]
    [ "${lines[0]}" = "demo-03-compiled.xsl" ]
    [ "${lines[1]}" = "demo-03-result.html" ]
    [ "${lines[2]}" = "demo-03-result.xml" ]
    [ "${lines[3]}" = "demo-03-sch-preprocessed.xsl" ]
    [ "${lines[4]}" = "demo-03-sch-preprocessed.xspec" ]
    [ "${lines[5]}" = "demo-03_classify-schematron.xml" ]
    [ "${lines[6]}" = "demo-03_xml-to-properties.xml" ]
}

@test "Ant with minimum properties (Schematron via XQS)" {
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi

    # Unset any preset args
    unset ANT_ARGS

    # Use a fresh dir, to avoid a residue of default output dir
    tutorial_copy="${work_dir}/tutorial ${RANDOM}"
    mkdir "${tutorial_copy}"
    cp xqs/phases-xqs.* "${tutorial_copy}"

    # Run
    # * Should work without phase #168
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=s \
        -Dxspec.basex.classpath="${BASEX_JAR}" \
        -Dxspec.xml="${tutorial_copy}/phases-xqs.xspec"
    [ "$status" -eq 0 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 2 / pending: 0 / failed: 0 / total: 2'$'\n'
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]

    # Verify default output dir
    # * Default clean.output.dir is false
    # * Default xspec.junit.enabled is false
    myrun env LC_ALL=C ls "${tutorial_copy}/xspec"
    [ "${#lines[@]}" = "6" ]
    [ "${lines[0]}" = "phases-xqs-compiled.xq" ]
    [ "${lines[1]}" = "phases-xqs-result.html" ]
    [ "${lines[2]}" = "phases-xqs-result.xml" ]
    [ "${lines[3]}" = "phases-xqs-sch-preprocessed.xspec" ]
    [ "${lines[4]}" = "phases-xqs_classify-schematron.xml" ]
    [ "${lines[5]}" = "phases-xqs_xml-to-properties.xml" ]
}

@test "Ant with minimum properties (XProc)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    # Unset any preset args
    unset ANT_ARGS

    # Use a fresh dir, to avoid a residue of default output dir
    tutorial_copy="${work_dir}/tutorial ${RANDOM}"
    mkdir "${tutorial_copy}"
    cp ../tutorial/xproc/*demo.* "${tutorial_copy}"
    cp ../tutorial/xproc/document.xml "${tutorial_copy}"

    # Run
    myrun ant \
        -buildfile ../build.xml \
        -lib "${XMLCALABASH3_JAR}" \
        -Dxspec.xmlcalabash.classpath="${XMLCALABASH3_JAR}" \
        -Dtest.type=p \
        -Dxspec.xml="${tutorial_copy}/xproc-testing-demo.xspec"

    # Default xspec.fail is true
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 2 / pending: 0 / failed: 1 / total: 3'$'\n'
    [ "${lines[${#lines[@]} - 4]}" = "BUILD FAILED" ]

    # Verify default output dir
    # * Default clean.output.dir is false
    # * Default xspec.coverage.enabled is false
    # * Default xspec.junit.enabled is false
    myrun env LC_ALL=C ls "${tutorial_copy}/xspec"
    [ "${#lines[@]}" = "5" ]
    [ "${lines[0]}" = "xproc-testing-demo-compiled.xsl" ]
    [ "${lines[1]}" = "xproc-testing-demo-pipelines.xpl" ]
    [ "${lines[2]}" = "xproc-testing-demo-result.html" ]
    [ "${lines[3]}" = "xproc-testing-demo-result.xml" ]
    [ "${lines[4]}" = "xproc-testing-demo_xml-to-properties.xml" ]

    # HTML report file contains CSS inline
    myrun java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${tutorial_copy}/xspec/xproc-testing-demo-result.html" \
        -xsl:check-html-css.xsl
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "true" ]
}

#
# Catalog file path (Ant)
#
#     Test 'catalog' property containing multiple file paths (relative and absolute)
#

@test "Ant with catalog file path (XSLT)" {
    if [ -z "${SAXON_BUG_7127_FIXED}" ]; then
        skip "Saxon bug 7127"
    fi

    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -lib "${APACHE_XMLRESOLVER_JAR}" \
        -Dcatalog="test/catalog/01/catalog-public.xml;${PWD}/catalog/01/catalog-rewriteURI.xml" \
        -Dxspec.xml="${PWD}/catalog/catalog-01_stylesheet.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 5 / pending: 0 / failed: 0 / total: 5" ]
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]
}

@test "Ant with catalog file path (XQuery)" {
    if [ -z "${XQUERY_CATALOG_BUGS_FIXED}" ]; then
        skip "BaseX bug reported 2026-10-29 or Saxon bug 7127 or 7308"
    fi
    if [ "${XQUERY_PROCESSOR}" = "basex" ]; then
        export BASEX_TRUSTEXTERNAL_OPTION=-Dbasex.custom.options="-OTRUSTEXTERNAL=true"
    fi

    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -lib "${APACHE_XMLRESOLVER_JAR}" \
        -Dcatalog="test/catalog/01/catalog-public.xml;${PWD}/catalog/01/catalog-rewriteURI.xml" \
        -Dtest.type=q \
        -Dxspec.xquery.processor="${XQUERY_PROCESSOR}" \
        -Dxspec.basex.classpath="${BASEX_JAR}" \
        ${BASEX_TRUSTEXTERNAL_OPTION:+"$BASEX_TRUSTEXTERNAL_OPTION"} \
        -Dxspec.xml="${PWD}/catalog/catalog-01_query.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 3 / pending: 0 / failed: 0 / total: 3" ]
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]
}

@test "Ant with catalog file path (Schematron)" {
    if [ -z "${SAXON_BUG_7127_FIXED}" ]; then
        skip "Saxon bug 7127"
    fi

    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -lib "${APACHE_XMLRESOLVER_JAR}" \
        -Dcatalog="test/catalog/01/catalog-public.xml;${PWD}/catalog/01/catalog-rewriteURI.xml" \
        -Dtest.type=s \
        -Dxspec.xml="${PWD}/catalog/catalog-01_schematron.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 5 / pending: 0 / failed: 0 / total: 5" ]
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]
}

@test "Ant with catalog file path (Schematron via XQS)" {
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -lib "${APACHE_XMLRESOLVER_JAR}" \
        -Dcatalog="test/catalog/03/catalog-public.xml;${PWD}/catalog/03/catalog-rewriteURI.xml" \
        -Dtest.type=s \
        -Dxspec.basex.classpath="${BASEX_JAR}" \
        -Dbasex.custom.options="-OTRUSTEXTERNAL=true" \
        -Dxspec.xml="${PWD}/catalog/catalog-03_schematron-xqs.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 4 / pending: 0 / failed: 0 / total: 4" ]
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]
}

@test "Ant with catalog file path (XProc)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    myrun ant \
        -buildfile ../build.xml \
        -lib "${XMLCALABASH3_JAR}" \
        -lib "${APACHE_XMLRESOLVER_JAR}" \
        -Dxspec.xmlcalabash.classpath="${XMLCALABASH3_JAR}" \
        -Dtest.type=p \
        -Dcatalog="test/catalog/01/catalog-public.xml;${PWD}/catalog/01/catalog-rewriteURI.xml" \
        -Dxspec.xml="${PWD}/catalog/catalog-01_xproc.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 6 / pending: 0 / failed: 0 / total: 6" ]
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]
}

#
# Catalog file URI (Ant)
#
#     Test 'catalog' property containing multiple URIs (relative and absolute)
#

@test "Ant with catalog file URI (XSLT)" {
    if [ -z "${SAXON_BUG_7127_FIXED}" ]; then
        skip "Saxon bug 7127"
    fi

    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -lib "${APACHE_XMLRESOLVER_JAR}" \
        -Dcatalog="test/catalog/01/catalog-public.xml;file:${PWD}/catalog/01/catalog-rewriteURI.xml" \
        -Dcatalog.is.uri=true \
        -Dxspec.xml="${PWD}/catalog/catalog-01_stylesheet.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 5 / pending: 0 / failed: 0 / total: 5" ]
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]
}

@test "Ant with catalog file URI (XQuery)" {
    if [ -z "${XQUERY_CATALOG_BUGS_FIXED}" ]; then
        skip "BaseX bug reported 2026-10-29 or Saxon bug 7127 or 7308"
    fi
    if [ "${XQUERY_PROCESSOR}" = "basex" ]; then
        export BASEX_TRUSTEXTERNAL_OPTION=-Dbasex.custom.options="-OTRUSTEXTERNAL=true"
    fi

    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -lib "${APACHE_XMLRESOLVER_JAR}" \
        -Dcatalog="test/catalog/01/catalog-public.xml;file:${PWD}/catalog/01/catalog-rewriteURI.xml" \
        -Dcatalog.is.uri=true \
        -Dtest.type=q \
        -Dxspec.xquery.processor="${XQUERY_PROCESSOR}" \
        -Dxspec.basex.classpath="${BASEX_JAR}" \
        ${BASEX_TRUSTEXTERNAL_OPTION:+"$BASEX_TRUSTEXTERNAL_OPTION"} \
        -Dxspec.xml="${PWD}/catalog/catalog-01_query.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 3 / pending: 0 / failed: 0 / total: 3" ]
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]
}

@test "Ant with catalog file URI (Schematron)" {
    if [ -z "${SAXON_BUG_7127_FIXED}" ]; then
        skip "Saxon bug 7127"
    fi

    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -lib "${APACHE_XMLRESOLVER_JAR}" \
        -Dcatalog="test/catalog/01/catalog-public.xml;file:${PWD}/catalog/01/catalog-rewriteURI.xml" \
        -Dcatalog.is.uri=true \
        -Dtest.type=s \
        -Dxspec.xml="${PWD}/catalog/catalog-01_schematron.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 5 / pending: 0 / failed: 0 / total: 5" ]
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]
}

@test "Ant with catalog file URI (Schematron via XQS)" {
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -lib "${APACHE_XMLRESOLVER_JAR}" \
        -Dcatalog="test/catalog/03/catalog-public.xml;file:${PWD}/catalog/03/catalog-rewriteURI.xml" \
        -Dcatalog.is.uri=true \
        -Dtest.type=s \
        -Dxspec.basex.classpath="${BASEX_JAR}" \
        -Dbasex.custom.options="-OTRUSTEXTERNAL=true" \
        -Dxspec.xml="${PWD}/catalog/catalog-03_schematron-xqs.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 4 / pending: 0 / failed: 0 / total: 4" ]
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]
}

@test "Ant with catalog file URI (XProc)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    myrun ant \
        -buildfile ../build.xml \
        -lib "${XMLCALABASH3_JAR}" \
        -lib "${APACHE_XMLRESOLVER_JAR}" \
        -Dxspec.xmlcalabash.classpath="${XMLCALABASH3_JAR}" \
        -Dtest.type=p \
        -Dcatalog="test/catalog/01/catalog-public.xml;file:${PWD}/catalog/01/catalog-rewriteURI.xml" \
        -Dcatalog.is.uri=true \
        -Dxspec.xml="${PWD}/catalog/catalog-01_xproc.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 6 / pending: 0 / failed: 0 / total: 6" ]
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]
}

#
# Ant catalog.is.uri=true without setting catalog
#

@test "Ant catalog.is.uri=true without setting catalog" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dcatalog.is.uri=true \
        -Dxspec.fail=false \
        -Dxspec.xml="tutorial/escape-for-regex.xspec"
    [ "$status" -eq 0 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 5 / pending: 0 / failed: 1 / total: 6'$'\n'
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]

    # -Dxspec.dir (from setup()) was honored, but temporary catalog was not created
    myrun ls "${TEST_DIR}"
    [ "${#lines[@]}" = "3" ]
    [ "${lines[0]}" = "escape-for-regex-compiled.xsl" ]
    [ "${lines[1]}" = "escape-for-regex-result.html" ]
    [ "${lines[2]}" = "escape-for-regex-result.xml" ]
}

#
# xspec.fail (Ant)
#

@test "Ant with xspec.fail=false continues on test failure (XSLT)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dxspec.fail=false \
        -Dxspec.xml="${PWD}/../tutorial/escape-for-regex.xspec"
    [ "$status" -eq 0 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 5 / pending: 0 / failed: 1 / total: 6'$'\n'
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]
}

@test "Ant with xspec.fail=true makes the build fail on test failure before cleanup (XSLT)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dclean.output.dir=true \
        -Dxspec.fail=true \
        -Dxspec.xml="${PWD}/../tutorial/escape-for-regex.xspec"
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 5 / pending: 0 / failed: 1 / total: 6'$'\n'
    [ "${lines[${#lines[@]} - 4]}" = "BUILD FAILED" ]

    # Verify the build fails before cleanup
    myrun ls "${TEST_DIR}"
    [ "${#lines[@]}" = "4" ]
}

#
# Ant verbose test.type
#	Last char is capitalized to verify case-insensitiveness
#

@test "Ant verbose test.type (XSLT)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=xslT \
        -Dxspec.xml="${PWD}/../tutorial/escape-for-regex.xspec"
    assert_regex "${output}" $'\n''     \[xslt\] passed: 5 / pending: 0 / failed: 1 / total: 6'$'\n'
}

@test "Ant verbose test.type (XQuery)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=xquerY \
        -Dxspec.xquery.processor="${XQUERY_PROCESSOR}" \
        -Dxspec.basex.classpath="${BASEX_JAR}" \
        -Dxspec.xml="${PWD}/../tutorial/xquery-tutorial.xspec"
    assert_regex "${output}" $'\n''     \[xslt\] passed: 1 / pending: 0 / failed: 0 / total: 1'$'\n'
}

@test "Ant verbose test.type (Schematron)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dclean.output.dir=true \
        -Dtest.type=schematroN \
        -Dxspec.xml="${PWD}/../tutorial/schematron/demo-01.xspec"
    assert_regex "${output}" $'\n''     \[xslt\] passed: 3 / pending: 0 / failed: 0 / total: 3'$'\n'
}

#
# Ant various properties
#

@test "Ant for Schematron with various properties except catalog and xspec.fail" {
    build_xml="${work_dir}/build ${RANDOM}.xml"

    # For testing -Dxspec.project.dir
    cp ../build.xml "${build_xml}"

    # Run
    myrun ant \
        -buildfile "${build_xml}" \
        -lib "${SAXON_ANT_LIB}" \
        -Dclean.output.dir=true \
        -Dxspec.result.html="${work_dir}/some-test-report.html" \
        -Dxspec.project.dir="${PWD}/.." \
        -Dxspec.properties="${PWD}/schematron/schematron.properties" \
        -Dxspec.xml="${PWD}/../tutorial/schematron/demo-03.xspec"
    [ "$status" -eq 0 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 10 / pending: 1 / failed: 0 / total: 11'$'\n'
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]

    # Verify xspec.result.html (language-agnostic; tested with Schematron for convenience)
    [ -f "${work_dir}/some-test-report.html" ]

    # Verify clean.output.dir=true (note that setup() uses -Dxspec.dir=${TEST_DIR}, not default output dir)
    assert_leaf_dir_not_exist "${TEST_DIR}"
}

#
# Catalog file path (CLI) (-catalog)
#
#     Test -catalog specifying multiple file paths (relative and absolute)
#

@test "CLI with -catalog file path (XSLT)" {
    if [ -z "${SAXON_BUG_7127_FIXED}" ]; then
        skip "Saxon bug 7127"
    fi

    space_dir="${work_dir}/cat a log ${RANDOM}"
    if [ -z "${XMLRESOLVERORG_XMLRESOLVER_BUG_117_FIXED}" ]; then
        space_dir="${work_dir}/catalog${RANDOM}"
    fi

    mkdir -p "${space_dir}/01"
    cp catalog/catalog-01* "${space_dir}"
    cp catalog/01/* "${space_dir}/01"

    myrun ../bin/xspec.sh \
        -catalog "catalog/01/catalog-public.xml;${space_dir}/01/catalog-rewriteURI.xml" \
        "${space_dir}/catalog-01_stylesheet.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[20]}" = "passed: 5 / pending: 0 / failed: 0 / total: 5" ]
}

@test "CLI with -catalog file path (XQuery)" {
    if [ -z "${XQUERY_CATALOG_BUGS_FIXED}" ]; then
        skip "BaseX bug reported 2026-10-29 or Saxon bug 7127 or 7308"
    fi
    if [ "${XQUERY_PROCESSOR}" = "basex" ]; then
        export BASEX_CUSTOM_OPTIONS=-OTRUSTEXTERNAL=true
    fi

    space_dir="${work_dir}/cat a log ${RANDOM}"
    if [ -z "${XMLRESOLVERORG_XMLRESOLVER_BUG_117_FIXED}" ]; then
        space_dir="${work_dir}/catalog${RANDOM}"
    fi

    mkdir -p "${space_dir}/01"
    cp catalog/catalog-01* "${space_dir}"
    cp catalog/01/* "${space_dir}/01"

    myrun ../bin/xspec.sh \
        -catalog "catalog/01/catalog-public.xml;${space_dir}/01/catalog-rewriteURI.xml" \
        -q \
        "${space_dir}/catalog-01_query.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[9]}" = "passed: 3 / pending: 0 / failed: 0 / total: 3" ]
}

@test "CLI with -catalog file path (Schematron)" {
    if [ -z "${SAXON_BUG_7127_FIXED}" ]; then
        skip "Saxon bug 7127"
    fi

    space_dir="${work_dir}/cat a log ${RANDOM}"
    if [ -z "${XMLRESOLVERORG_XMLRESOLVER_BUG_117_FIXED}" ]; then
        space_dir="${work_dir}/catalog${RANDOM}"
    fi

    mkdir -p "${space_dir}/01"
    cp catalog/catalog-01* "${space_dir}"
    cp catalog/01/* "${space_dir}/01"

    myrun ../bin/xspec.sh \
        -catalog "catalog/01/catalog-public.xml;${space_dir}/01/catalog-rewriteURI.xml" \
        -s \
        "${space_dir}/catalog-01_schematron.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[25]}" = "passed: 5 / pending: 0 / failed: 0 / total: 5" ]
}

@test "CLI with -catalog file path (Schematron via XQS)" {
    export BASEX_CUSTOM_OPTIONS=-OTRUSTEXTERNAL=true

    space_dir="${work_dir}/cat a log ${RANDOM}"
    if [ -z "${XMLRESOLVERORG_XMLRESOLVER_BUG_117_FIXED}" ]; then
        space_dir="${work_dir}/catalog${RANDOM}"
    fi
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi

    mkdir -p "${space_dir}/03"
    cp catalog/catalog-03* "${space_dir}"
    cp catalog/03/* "${space_dir}/03"

    myrun ../bin/xspec.sh \
        -catalog "catalog/03/catalog-public.xml;${space_dir}/03/catalog-rewriteURI.xml" \
        -s \
        "${space_dir}/catalog-03_schematron-xqs.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[3]}" = "Converting Schematron XSpec into XQuery XSpec..." ]
    [ "${lines[12]}" = "passed: 4 / pending: 0 / failed: 0 / total: 4" ]
}

@test "CLI with -catalog file path (XProc)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    space_dir="${work_dir}/cat a log ${RANDOM}"
    if [ -z "${XMLRESOLVERORG_XMLRESOLVER_BUG_117_FIXED}" ]; then
        space_dir="${work_dir}/catalog${RANDOM}"
    fi

    mkdir -p "${space_dir}/01"
    cp catalog/catalog-01* "${space_dir}"
    cp catalog/01/* "${space_dir}/01"

    export SAXON_CP="${XMLCALABASH3_JAR}"
    myrun ../bin/xspec.sh -p \
        -catalog "catalog/01/catalog-public.xml;${space_dir}/01/catalog-rewriteURI.xml" \
        "${space_dir}/catalog-01_xproc.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[24]}" = "passed: 6 / pending: 0 / failed: 0 / total: 6" ]
}

#
# Catalog file URI (CLI) (-catalog)
#
#     Test -catalog specifying multiple file URIs (absolute, no relative)
#

@test "CLI with -catalog file URI (XSLT)" {
    if [ -z "${SAXON_BUG_7127_FIXED}" ]; then
        skip "Saxon bug 7127"
    fi

    myrun ../bin/xspec.sh \
        -catalog "file:${PWD}/catalog/01/catalog-public.xml;file:${PWD}/catalog/01/catalog-rewriteURI.xml" \
        catalog/catalog-01_stylesheet.xspec
    [ "$status" -eq 0 ]
    [ "${lines[20]}" = "passed: 5 / pending: 0 / failed: 0 / total: 5" ]
}

@test "CLI with -catalog file URI (XQuery)" {
    if [ -z "${XQUERY_CATALOG_BUGS_FIXED}" ]; then
        skip "BaseX bug reported 2026-10-29 or Saxon bug 7127 or 7308"
    fi
    if [ "${XQUERY_PROCESSOR}" = "basex" ]; then
        export BASEX_CUSTOM_OPTIONS=-OTRUSTEXTERNAL=true
    fi

    myrun ../bin/xspec.sh \
        -catalog "file:${PWD}/catalog/01/catalog-public.xml;file:${PWD}/catalog/01/catalog-rewriteURI.xml" \
        -q \
        catalog/catalog-01_query.xspec
    [ "$status" -eq 0 ]
    [ "${lines[9]}" = "passed: 3 / pending: 0 / failed: 0 / total: 3" ]
}

@test "CLI with -catalog file URI (Schematron)" {
    if [ -z "${SAXON_BUG_7127_FIXED}" ]; then
        skip "Saxon bug 7127"
    fi

    myrun ../bin/xspec.sh \
        -catalog "file:${PWD}/catalog/01/catalog-public.xml;file:${PWD}/catalog/01/catalog-rewriteURI.xml" \
        -s \
        catalog/catalog-01_schematron.xspec
    [ "$status" -eq 0 ]
    [ "${lines[25]}" = "passed: 5 / pending: 0 / failed: 0 / total: 5" ]
}

@test "CLI with -catalog file URI (Schematron via XQS)" {
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi

    export BASEX_CUSTOM_OPTIONS=-OTRUSTEXTERNAL=true
    myrun ../bin/xspec.sh \
        -catalog "file:${PWD}/catalog/03/catalog-public.xml;file:${PWD}/catalog/03/catalog-rewriteURI.xml" \
        -s \
        catalog/catalog-03_schematron-xqs.xspec
    [ "$status" -eq 0 ]
    [ "${lines[3]}" = "Converting Schematron XSpec into XQuery XSpec..." ]
    [ "${lines[12]}" = "passed: 4 / pending: 0 / failed: 0 / total: 4" ]
}

@test "CLI with -catalog file URI (XProc)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    export SAXON_CP="${XMLCALABASH3_JAR}"
    myrun ../bin/xspec.sh -p \
        -catalog "file:${PWD}/catalog/01/catalog-public.xml;file:${PWD}/catalog/01/catalog-rewriteURI.xml" \
        catalog/catalog-01_xproc.xspec
    [ "$status" -eq 0 ]
    [ "${lines[24]}" = "passed: 6 / pending: 0 / failed: 0 / total: 6" ]
}

#
# Catalog file path (CLI) (XML_CATALOG)
#
#     Test XML_CATALOG containing multiple file paths (relative and absolute)
#

@test "CLI with XML_CATALOG file path (XSLT)" {
    if [ -z "${SAXON_BUG_7127_FIXED}" ]; then
        skip "Saxon bug 7127"
    fi

    space_dir="${work_dir}/cat a log ${RANDOM}"
    if [ -z "${XMLRESOLVERORG_XMLRESOLVER_BUG_117_FIXED}" ]; then
        space_dir="${work_dir}/catalog${RANDOM}"
    fi

    mkdir -p "${space_dir}/01"
    cp catalog/catalog-01* "${space_dir}"
    cp catalog/01/* "${space_dir}/01"

    export XML_CATALOG="catalog/01/catalog-public.xml;${space_dir}/01/catalog-rewriteURI.xml"

    myrun ../bin/xspec.sh "${space_dir}/catalog-01_stylesheet.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[20]}" = "passed: 5 / pending: 0 / failed: 0 / total: 5" ]
}

@test "CLI with XML_CATALOG file path (XQuery)" {
    if [ -z "${XQUERY_CATALOG_BUGS_FIXED}" ]; then
        skip "BaseX bug reported 2026-10-29 or Saxon bug 7127 or 7308"
    fi
    if [ "${XQUERY_PROCESSOR}" = "basex" ]; then
        export BASEX_CUSTOM_OPTIONS=-OTRUSTEXTERNAL=true
    fi

    space_dir="${work_dir}/cat a log ${RANDOM}"
    if [ -z "${XMLRESOLVERORG_XMLRESOLVER_BUG_117_FIXED}" ]; then
        space_dir="${work_dir}/catalog${RANDOM}"
    fi

    mkdir -p "${space_dir}/01"
    cp catalog/catalog-01* "${space_dir}"
    cp catalog/01/* "${space_dir}/01"

    export XML_CATALOG="catalog/01/catalog-public.xml;${space_dir}/01/catalog-rewriteURI.xml"

    myrun ../bin/xspec.sh -q "${space_dir}/catalog-01_query.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[9]}" = "passed: 3 / pending: 0 / failed: 0 / total: 3" ]
}

@test "CLI with XML_CATALOG file path (Schematron)" {
    if [ -z "${SAXON_BUG_7127_FIXED}" ]; then
        skip "Saxon bug 7127"
    fi

    space_dir="${work_dir}/cat a log ${RANDOM}"
    if [ -z "${XMLRESOLVERORG_XMLRESOLVER_BUG_117_FIXED}" ]; then
        space_dir="${work_dir}/catalog${RANDOM}"
    fi

    mkdir -p "${space_dir}/01"
    cp catalog/catalog-01* "${space_dir}"
    cp catalog/01/* "${space_dir}/01"

    export XML_CATALOG="catalog/01/catalog-public.xml;${space_dir}/01/catalog-rewriteURI.xml"

    myrun ../bin/xspec.sh -s "${space_dir}/catalog-01_schematron.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[25]}" = "passed: 5 / pending: 0 / failed: 0 / total: 5" ]
}

@test "CLI with XML_CATALOG file path (XProc)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    space_dir="${work_dir}/cat a log ${RANDOM}"
    if [ -z "${XMLRESOLVERORG_XMLRESOLVER_BUG_117_FIXED}" ]; then
        space_dir="${work_dir}/catalog${RANDOM}"
    fi

    mkdir -p "${space_dir}/01"
    cp catalog/catalog-01* "${space_dir}"
    cp catalog/01/* "${space_dir}/01"

    export SAXON_CP="${XMLCALABASH3_JAR}"
    export XML_CATALOG="catalog/01/catalog-public.xml;${space_dir}/01/catalog-rewriteURI.xml"

    myrun ../bin/xspec.sh -p "${space_dir}/catalog-01_xproc.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[24]}" = "passed: 6 / pending: 0 / failed: 0 / total: 6" ]
}

#
# Catalog file URI (CLI) (XML_CATALOG)
#
#     Test XML_CATALOG containing multiple file URIs (absolute, no relative)
#

@test "CLI with XML_CATALOG file URI (XSLT)" {
    if [ -z "${SAXON_BUG_7127_FIXED}" ]; then
        skip "Saxon bug 7127"
    fi

    export XML_CATALOG="file:${PWD}/catalog/01/catalog-public.xml;file:${PWD}/catalog/01/catalog-rewriteURI.xml"

    myrun ../bin/xspec.sh "catalog/catalog-01_stylesheet.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[20]}" = "passed: 5 / pending: 0 / failed: 0 / total: 5" ]
}

@test "CLI with XML_CATALOG file URI (XQuery)" {
    if [ -z "${XQUERY_CATALOG_BUGS_FIXED}" ]; then
        skip "BaseX bug reported 2026-10-29 or Saxon bug 7127 or 7308"
    fi
    if [ "${XQUERY_PROCESSOR}" = "basex" ]; then
        export BASEX_CUSTOM_OPTIONS=-OTRUSTEXTERNAL=true
    fi

    export XML_CATALOG="file:${PWD}/catalog/01/catalog-public.xml;file:${PWD}/catalog/01/catalog-rewriteURI.xml"

    myrun ../bin/xspec.sh -q "catalog/catalog-01_query.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[9]}" = "passed: 3 / pending: 0 / failed: 0 / total: 3" ]
}

@test "CLI with XML_CATALOG file URI (Schematron)" {
    if [ -z "${SAXON_BUG_7127_FIXED}" ]; then
        skip "Saxon bug 7127"
    fi

    export XML_CATALOG="file:${PWD}/catalog/01/catalog-public.xml;file:${PWD}/catalog/01/catalog-rewriteURI.xml"

    myrun ../bin/xspec.sh -s "catalog/catalog-01_schematron.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[25]}" = "passed: 5 / pending: 0 / failed: 0 / total: 5" ]
}

@test "CLI with XML_CATALOG file URI (XProc)" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    export SAXON_CP="${XMLCALABASH3_JAR}"
    export XML_CATALOG="file:${PWD}/catalog/01/catalog-public.xml;file:${PWD}/catalog/01/catalog-rewriteURI.xml"

    myrun ../bin/xspec.sh -p "catalog/catalog-01_xproc.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[24]}" = "passed: 6 / pending: 0 / failed: 0 / total: 6" ]
}

#
# $x:xspec-uri with usage of catalog file (XML_CATALOG)
#
#     Test value of $x:xspec-uri with file imported via XML Catalog
#

@test "$x:xspec-uri with file imported via XML Catalog (XSLT)" {
    export XML_CATALOG="catalog/01/catalog-rewriteURI.xml"

    myrun ../bin/xspec.sh "catalog/catalog-01_xspec-uri.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[19]}" = "passed: 5 / pending: 0 / failed: 0 / total: 5" ]
}

@test "$x:xspec-uri with file imported via XML Catalog (XQuery)" {
    export XML_CATALOG="catalog/01/catalog-rewriteURI.xml"

    myrun ../bin/xspec.sh -q "catalog/catalog-01_xspec-uri.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[9]}" = "passed: 5 / pending: 0 / failed: 0 / total: 5" ]
}

@test "$x:xspec-uri with file imported via XML Catalog (Schematron)" {
    export XML_CATALOG="catalog/01/catalog-rewriteURI.xml"

    myrun ../bin/xspec.sh -s "catalog/catalog-01_xspec-uri.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[24]}" = "passed: 5 / pending: 0 / failed: 0 / total: 5" ]
}

#
# SAXON_HOME (CLI)
#     Note: In Saxon 11 and later, XSpec does not care about XMLResolver.org XML Resolver jar file location. XSpec user should make sure it's available.
#

@test "invoking xspec using SAXON_HOME finds Saxon jar" {
    # Set up SAXON_HOME
    export SAXON_HOME="${work_dir}/saxon ${RANDOM}"
    mkdir "${SAXON_HOME}"
    cp "${SAXON_JAR}" "${SAXON_HOME}"

    # Unset SAXON_CP, otherwise SAXON_HOME is ignored.
    unset SAXON_CP

    # To avoid "No license file found" warning on commercial Saxon
    saxon_license="$(dirname -- "${SAXON_JAR}")/saxon-license.lic"
    if [ -f "${saxon_license}" ]; then
        cp "${saxon_license}" "${SAXON_HOME}"
    fi

    # Run
    myrun ../bin/xspec.sh \
        -catalog "catalog/01/catalog-public.xml;catalog/01/catalog-rewriteURI.xml" \
        catalog/catalog-01_stylesheet.xspec
    # If Java located net.sf.saxon.Transform.main, then it means CLI constructed SAXON_CP from SAXON_HOME successfully.
    # ClassNotFoundException for org.xmlresolver.Resolver (Saxon 12) or org.xmlresolver.ResolverConfiguration (Saxon 13)
    # is expected, as XMLResolver.org XML Resolver jar is missing from SAXON_HOME/lib/ subdirectory deliberately.
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''Creating Test Runner\.\.\.'$'\n''Exception in thread '
    assert_regex "${output}" $'\n\t''at net\.sf\.saxon\.Transform\.main\('
    assert_regex "${output}" $'\n''Caused by: java\.lang\.ClassNotFoundException: org\.xmlresolver\.Resolver(Configuration)?'$'\n'
}

#
# Catalog Saxon bug https://saxonica.plan.io/issues/3025/
#
#     This test must specify the catalog parameter as an absolute native file path.
#

@test "Catalog Saxon bug 3025 (CLI)" {
    myrun ../bin/xspec.sh \
        -catalog "${PWD}/catalog/02/catalog.xml" \
        catalog/catalog-02.xspec
    [ "$status" -eq 0 ]
    [ "${lines[12]}" = "passed: 1 / pending: 0 / failed: 0 / total: 1" ]
}

@test "Catalog Saxon bug 3025 (Ant)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -lib "${APACHE_XMLRESOLVER_JAR}" \
        -Dcatalog="${PWD}/catalog/02/catalog.xml" \
        -Dxspec.xml="${PWD}/catalog/catalog-02.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 1 / pending: 0 / failed: 0 / total: 1" ]
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]
}

#
# saxon.custom.options (Ant)
#

@test "Ant for XSLT with saxon.custom.options" {
    # Test with a space in file name
    saxon_config="${work_dir}/saxon config ${RANDOM}.xml"
    cp saxon-custom-options/config.xml "${saxon_config}"

    # via properties file, to convey the options in a stable manner...
    xspec_properties="${work_dir}/xspec.properties"
    echo "saxon.custom.options=-config:\"${saxon_config}\" -t" > "${xspec_properties}"

    # Use of XML catalog demonstrates compatibility with RECOGNIZE_URI_QUERY_PARAMETERS in Saxon 11 and later
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dcatalog="${PWD}/saxon-custom-options/catalog-rewriteURI.xml" \
        -Dxspec.properties="${xspec_properties}" \
        -Dxspec.xml="${PWD}/saxon-custom-options/test.xspec"
    [ "$status" -eq 0 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 3 / pending: 0 / failed: 0 / total: 3'$'\n'
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]

    # Verify '-t'
    assert_regex "${output}" $'\n''     \[java\] Memory used:'
}

@test "Ant for XQuery with saxon.custom.options" {
    # Test with a space in file name
    saxon_config="${work_dir}/saxon config ${RANDOM}.xml"
    cp saxon-custom-options/config.xml "${saxon_config}"

    # via properties file, to convey the options in a stable manner...
    xspec_properties="${work_dir}/xspec.properties"
    echo "saxon.custom.options=-config:\"${saxon_config}\" -t" > "${xspec_properties}"

    # Use of XML catalog demonstrates compatibility with RECOGNIZE_URI_QUERY_PARAMETERS in Saxon 11 and later
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dcatalog="${PWD}/saxon-custom-options/catalog-rewriteURI.xml" \
        -Dtest.type=q \
        -Dxspec.properties="${xspec_properties}" \
        -Dxspec.xml="${PWD}/saxon-custom-options/test.xspec"
    [ "$status" -eq 0 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 3 / pending: 0 / failed: 0 / total: 3'$'\n'
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]

    # Verify '-t'
    assert_regex "${output}" $'\n''     \[java\] Memory used:'
}

#
# SAXON_CUSTOM_OPTIONS (CLI)
#

@test "invoking xspec for XSLT with SAXON_CUSTOM_OPTIONS" {
    # Test with a space in file name
    saxon_config="${work_dir}/saxon config ${RANDOM}.xml"
    cp saxon-custom-options/config.xml "${saxon_config}"

    export SAXON_CUSTOM_OPTIONS="\"-config:${saxon_config}\" -t"
    # Use of XML catalog demonstrates compatibility with RECOGNIZE_URI_QUERY_PARAMETERS in Saxon 11 and later
    myrun ../bin/xspec.sh -catalog saxon-custom-options/catalog-rewriteURI.xml saxon-custom-options/test.xspec
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 3]}" = "passed: 3 / pending: 0 / failed: 0 / total: 3" ]

    # Verify '-t'
    assert_regex "${output}" $'\n''Memory used:'
}

@test "invoking xspec for xquery with SAXON_CUSTOM_OPTIONS" {
    # Test with a space in file name
    # Case name uses xquery, not XQuery, so "basex" test environment skips this case
    saxon_config="${work_dir}/saxon config ${RANDOM}.xml"
    cp saxon-custom-options/config.xml "${saxon_config}"

    export SAXON_CUSTOM_OPTIONS="\"-config:${saxon_config}\" -t"
    # Use of XML catalog demonstrates compatibility with RECOGNIZE_URI_QUERY_PARAMETERS in Saxon 11 and later
    myrun ../bin/xspec.sh -catalog saxon-custom-options/catalog-rewriteURI.xml -q saxon-custom-options/test.xspec
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 3]}" = "passed: 3 / pending: 0 / failed: 0 / total: 3" ]

    # Verify '-t'
    assert_regex "${output}" $'\n''Memory used:'
}

#
# Coverage (Ant)
#

@test "Ant for XSLT with coverage creates report files" {
    if [ -z "${XSLT_SUPPORTS_COVERAGE}" ]; then
        skip "XSLT_SUPPORTS_COVERAGE is not defined"
    fi

    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dxspec.coverage.enabled=true \
        -Dxspec.xml="${PWD}/../tutorial/coverage/demo.xspec"
    [ "$status" -eq 0 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 1 / pending: 0 / failed: 0 / total: 1'$'\n'
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]

    # XML and HTML report file
    [ -f "${TEST_DIR}/demo-result.xml" ]
    [ -f "${TEST_DIR}/demo-result.html" ]

    # Coverage report HTML file is created and contains CSS inline
    myrun java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${TEST_DIR}/demo-coverage.html" \
        -xsl:check-html-css.xsl
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "true" ]
}

@test "Ant for XQuery with coverage fails" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=q \
        -Dxspec.coverage.enabled=true \
        -Dxspec.xml="${PWD}/../tutorial/xquery-tutorial.xspec"
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 4]}" = "BUILD FAILED" ]
    assert_regex "${lines[${#lines[@]} - 3]}" 'Coverage is supported only for XSLT'
}

@test "Ant for Schematron with coverage fails" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=s \
        -Dxspec.coverage.enabled=true \
        -Dxspec.xml="${PWD}/../tutorial/schematron/demo-01.xspec"
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 4]}" = "BUILD FAILED" ]
    assert_regex "${lines[${#lines[@]} - 3]}" 'Coverage is supported only for XSLT'
}

#
# JUnit (Ant)
#

@test "Ant for XSLT with JUnit creates report files" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dxspec.junit.enabled=true \
        -Dxspec.xml="${PWD}/../tutorial/escape-for-regex.xspec"
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 5 / pending: 0 / failed: 1 / total: 6'$'\n'
    [ "${lines[${#lines[@]} - 4]}" = "BUILD FAILED" ]

    # XML report file
    [ -f "${TEST_DIR}/escape-for-regex-result.xml" ]

    # HTML report file
    [ -f "${TEST_DIR}/escape-for-regex-result.html" ]

    # JUnit report file
    [ -f "${TEST_DIR}/escape-for-regex-junit.xml" ]
}

#
# Import order #185
#

@test "Import order #185 (CLI)" {
    myrun ../bin/xspec.sh issue-185/import-1.xspec
    [ "$status" -eq 0 ]
    [ "${lines[8]}" = "Scenario 1-1" ]
    [ "${lines[9]}" = "Scenario 1-2" ]
    [ "${lines[10]}" = "Scenario 1-3" ]
    [ "${lines[11]}" = "Scenario 2a-1" ]
    [ "${lines[12]}" = "Scenario 2a-2" ]
    [ "${lines[13]}" = "Scenario 2b-1" ]
    [ "${lines[14]}" = "Scenario 2b-2" ]
    [ "${lines[15]}" = "Scenario 3" ]
    [ "${lines[16]}" = "" ]
    [ "${lines[17]}" = "Formatting Report..." ]
}

@test "Import order #185 (Ant)" {
    ant_log="${work_dir}/ant.log"

    ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -logfile "${ant_log}" \
        -Dxspec.xml="${PWD}/issue-185/import-1.xspec"

    myrun grep -F " Scenario " "${ant_log}"
    [ "${#lines[@]}" = "8" ]
    [ "${lines[0]}" = "     [java] Scenario 1-1" ]
    [ "${lines[1]}" = "     [java] Scenario 1-2" ]
    [ "${lines[2]}" = "     [java] Scenario 1-3" ]
    [ "${lines[3]}" = "     [java] Scenario 2a-1" ]
    [ "${lines[4]}" = "     [java] Scenario 2a-2" ]
    [ "${lines[5]}" = "     [java] Scenario 2b-1" ]
    [ "${lines[6]}" = "     [java] Scenario 2b-2" ]
    [ "${lines[7]}" = "     [java] Scenario 3" ]
}

#
# Circular import #987
#

@test "Circular import #987 (CLI)" {
    myrun ../bin/xspec.sh issue-987_child.xspec
    [ "$status" -eq 0 ]
    [ "${lines[8]}" = "Scenario in child" ]
    [ "${lines[10]}" = "Scenario in parent" ]
    [ "${lines[14]}" = "passed: 2 / pending: 0 / failed: 0 / total: 2" ]

    # Use a fresh dir, to make the message line numbers predictable
    export TEST_DIR="${TEST_DIR}/parent ${RANDOM}"
    myrun ../bin/xspec.sh issue-987_parent.xspec
    [ "$status" -eq 0 ]
    [ "${lines[8]}" = "Scenario in parent" ]
    [ "${lines[10]}" = "Scenario in child" ]
    [ "${lines[14]}" = "passed: 2 / pending: 0 / failed: 0 / total: 2" ]
}

@test "Circular import #987 (Ant)" {
    #
    # Child
    #
    ant_log="${work_dir}/ant_child.log"

    ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -logfile "${ant_log}" \
        -Dxspec.xml="${PWD}/issue-987_child.xspec"

    myrun cat "${ant_log}"
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 2 / pending: 0 / failed: 0 / total: 2" ]

    myrun grep -F " Scenario in " "${ant_log}"
    [ "${#lines[@]}" = "2" ]
    [ "${lines[0]}" = "     [java] Scenario in child" ]
    [ "${lines[1]}" = "     [java] Scenario in parent" ]

    #
    # Parent
    #
    ant_log="${work_dir}/ant_parent.log"

    ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -logfile "${ant_log}" \
        -Dxspec.xml="${PWD}/issue-987_parent.xspec"

    myrun cat "${ant_log}"
    [ "${lines[${#lines[@]} - 16]}" = "     [xslt] passed: 2 / pending: 0 / failed: 0 / total: 2" ]

    myrun grep -F " Scenario in " "${ant_log}"
    [ "${#lines[@]}" = "2" ]
    [ "${lines[0]}" = "     [java] Scenario in parent" ]
    [ "${lines[1]}" = "     [java] Scenario in child" ]
}

#
# Boolean @test with any comparison factor
#

@test "Boolean @test with @as (XSLT)" {
    myrun ../bin/xspec.sh bad-assertion/boolean-test/as.xspec
    [ "$status" -eq 1 ]
    [ "${lines[10]}" = "ERROR in x:expect ('Boolean @test with @as should be error'): Boolean @test must not be accompanied by @as, @href, @select, or child node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "Boolean @test with @as (XQuery)" {
    myrun ../bin/xspec.sh -q bad-assertion/boolean-test/as.xspec
    [ "$status" -ne 0 ]
    assert_regex "${lines[8]}" "^.*FOER0000[^0-9] ERROR in x:expect \('Boolean @test with @as should be error'\):"
    # In the regex above, the [^0-9] expression matches either space (Saxon) or bracket (BaseX) but using [\] ]
    # doesn't seem to work on Ubuntu. So, just check that the error code uses the right number, e.g., not FOER00001.
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "Boolean @test with child node (XSLT)" {
    myrun ../bin/xspec.sh bad-assertion/boolean-test/child-node.xspec
    [ "$status" -eq 1 ]
    [ "${lines[10]}" = "ERROR in x:expect ('Boolean @test with child node should be error'): Boolean @test must not be accompanied by @as, @href, @select, or child node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "Boolean @test with child node (XQuery)" {
    myrun ../bin/xspec.sh -q bad-assertion/boolean-test/child-node.xspec
    [ "$status" -ne 0 ]
    assert_regex "${lines[8]}" "^.*FOER0000[^0-9] ERROR in x:expect \('Boolean @test with child node should be error'\):"
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "Boolean @test with @href (XSLT)" {
    myrun ../bin/xspec.sh bad-assertion/boolean-test/href.xspec
    [ "$status" -eq 1 ]
    [ "${lines[10]}" = "ERROR in x:expect ('Boolean @test with @href should be error'): Boolean @test must not be accompanied by @as, @href, @select, or child node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "Boolean @test with @href (XQuery)" {
    myrun ../bin/xspec.sh -q bad-assertion/boolean-test/href.xspec
    [ "$status" -ne 0 ]
    assert_regex "${lines[8]}" "^.*FOER0000[^0-9] ERROR in x:expect \('Boolean @test with @href should be error'\):"
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "Boolean @test with @select (XSLT)" {
    myrun ../bin/xspec.sh bad-assertion/boolean-test/select.xspec
    [ "$status" -eq 1 ]
    [ "${lines[10]}" = "ERROR in x:expect ('Boolean @test with @select should be error'): Boolean @test must not be accompanied by @as, @href, @select, or child node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "Boolean @test with @select (XQuery)" {
    myrun ../bin/xspec.sh -q bad-assertion/boolean-test/select.xspec
    [ "$status" -ne 0 ]
    assert_regex "${lines[8]}" "^.*FOER0000[^0-9] ERROR in x:expect \('Boolean @test with @select should be error'\):"
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

#
# Non-boolean @test with no comparison factors
#

@test "Non-boolean @test (empty sequence) with no comparison factors (XSLT)" {
    myrun ../bin/xspec.sh bad-assertion/non-boolean-test/empty.xspec
    [ "$status" -eq 1 ]
    [ "${lines[10]}" = "ERROR in x:expect ('Non-boolean @test (empty sequence) with no comparison factors should be error (even if child::x:label exists)'): Non-boolean @test must be accompanied by @as, @href, @select, or child node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "Non-boolean @test (empty sequence) with no comparison factors (XQuery)" {
    myrun ../bin/xspec.sh -q bad-assertion/non-boolean-test/empty.xspec
    [ "$status" -ne 0 ]
    assert_regex "${lines[8]}" "^.*FOER0000[^0-9] ERROR in x:expect \('Non-boolean @test \(empty sequence\) with no comparison.*"
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "Non-boolean @test (multiple xs:boolean) with no comparison factors (XSLT)" {
    myrun ../bin/xspec.sh bad-assertion/non-boolean-test/multiple-boolean.xspec
    [ "$status" -eq 1 ]
    [ "${lines[10]}" = "ERROR in x:expect ('Non-boolean @test (multiple xs:boolean) with no comparison factors should be error (even if child::x:label exists)'): Non-boolean @test must be accompanied by @as, @href, @select, or child node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "Non-boolean @test (multiple xs:boolean) with no comparison factors (XQuery)" {
    myrun ../bin/xspec.sh -q bad-assertion/non-boolean-test/multiple-boolean.xspec
    [ "$status" -ne 0 ]
    assert_regex "${lines[8]}" "^.*FOER0000[^0-9] ERROR in x:expect \('Non-boolean @test \(multiple xs:boolean\) with no comparison.*"
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "Non-boolean @test (node) with no comparison factors (XSLT)" {
    myrun ../bin/xspec.sh bad-assertion/non-boolean-test/node.xspec
    [ "$status" -eq 1 ]
    [ "${lines[10]}" = "ERROR in x:expect ('Non-boolean @test (node) with no comparison factors should be error (even if child::x:label exists)'): Non-boolean @test must be accompanied by @as, @href, @select, or child node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "Non-boolean @test (node) with no comparison factors (XQuery)" {
    myrun ../bin/xspec.sh -q bad-assertion/non-boolean-test/node.xspec
    [ "$status" -ne 0 ]
    assert_regex "${lines[8]}" "^.*FOER0000[^0-9] ERROR in x:expect \('Non-boolean @test \(node\) with no comparison factors should.*"
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

#
# Obsolete x:space
#

@test "Obsolete x:space" {
    myrun ../bin/xspec.sh obsolete-space/test.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''ERROR in x:space \(under '\''Using x:space'\''\): x:space is obsolete\. Use x:text instead\.'$'\n'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

#
# #423
#

# XML Calabash output in Oxygen 28.1 environment doesn't include XPDY0002,
# so look for message.
@test "XSLT selecting nodes without context should be error (XProc) #423" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi

    myrun java -jar "${XMLCALABASH3_JAR}" \
        --input:source=issue-423/test.xspec \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-xslt.xpl
    [ "$status" -eq 1 ]
    assert_regex "${lines[${#lines[@]} - 1]}" '.+: The context item is absent'
}

# Using BaseX because XML Calabash + Saxon produces a less specific error code
# (see https://codeberg.org/xmlcalabash/xmlcalabash3/issues/743)
@test "XQuery selecting nodes without context should be error (XProc) #423" {
    if [ -z "${XMLCALABASH3_JAR}" ]; then
        skip "XMLCALABASH3_JAR is not defined"
    fi
    if [ -z "${BASEX_JAR}" ]; then
        skip "BASEX_JAR is not defined"
    fi

    myrun java -cp "${XMLCALABASH3_JAR}:${XMLCALABASH3_DIR}/extra/*:${BASEX_JAR}" \
        com.xmlcalabash.app.Main \
        --configuration:../src/xproc3/schematron-xqs/xmlcalabash3-config.xml \
        --input:source=issue-423/test.xspec \
        xspec-home="file:${parent_dir_abs}/" \
        ../src/xproc3/run-xquery.xpl
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''.*\[XPDY0002\]'
}

@test "XSLT selecting nodes without context should be error (Ant) #423" {
    if [ -z "${SAXON_BUG_7123_FIXED}" ]; then
        skip "Saxon bug 7123"
    fi

    # Should be error even when xspec.fail=false
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dxspec.fail=false \
        -Dxspec.xml="${PWD}/../test/issue-423/test.xspec"
    [ "$status" -eq 2 ]
    assert_regex "${output}" $'\n''     \[java\]   XPDY0002[: ]'
    [ "${lines[${#lines[@]} - 4]}" = "BUILD FAILED" ]
}

@test "XSLT selecting nodes without context should be error (CLI) #423" {
    if [ -z "${SAXON_BUG_7123_FIXED}" ]; then
        skip "Saxon bug 7123"
    fi

    myrun ../bin/xspec.sh issue-423/test.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  XPDY0002[: ]'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "XSLT selecting nodes without context should be error (CLI -c) #423" {
    if [ -z "${XSLT_SUPPORTS_COVERAGE}" ]; then
        skip "XSLT_SUPPORTS_COVERAGE is not defined"
    fi
    if [ -z "${SAXON_BUG_7123_FIXED}" ]; then
        skip "Saxon bug 7123"
    fi

    myrun ../bin/xspec.sh -c issue-423/test.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  XPDY0002[: ]'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error collecting test coverage data" ]
}

@test "XQuery selecting nodes without context should be error (CLI) #423" {
    myrun ../bin/xspec.sh -q issue-423/test.xspec
    [ "$status" -ne 0 ]
    assert_regex "${output}" $'\n''.*XPDY0002.*'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

#
# @xquery-version
#

@test "Default @xquery-version" {
    ../bin/xspec.sh -q ../tutorial/xquery-tutorial.xspec

    myrun cat "${TEST_DIR}/xquery-tutorial-compiled.xq"
    [ "${lines[0]}" = 'xquery version "3.1";' ]
}

@test "Invalid @xquery-version should be error" {
    myrun ../bin/xspec.sh -q xquery-version/invalid.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" '.+XQST0031.+InVaLiD'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

#
# xspec.html.report.theme (Ant)
#

@test "Ant with non-default report-theme for result report HTML file" {
    ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dxspec.fail=false \
        -Dxspec.html.report.theme=whiteblack \
        -Dxspec.xml="${PWD}/../tutorial/escape-for-regex.xspec"

    myrun java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${TEST_DIR}/escape-for-regex-result.html" \
        -xsl:check-html-css.xsl \
        STYLE-CONTAINS="test-report-colors-whiteblack.css"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "true" ]
}

@test "Ant with non-default report-theme for coverage report HTML file" {
    if [ -z "${XSLT_SUPPORTS_COVERAGE}" ]; then
        skip "XSLT_SUPPORTS_COVERAGE is not defined"
    fi

    ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dxspec.coverage.enabled=true \
        -Dxspec.html.report.theme=whiteblack \
        -Dxspec.xml="${PWD}/../tutorial/coverage/demo.xspec"

    myrun java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${TEST_DIR}/demo-coverage.html" \
        -xsl:check-html-css.xsl \
        STYLE-CONTAINS="test-report-colors-whiteblack.css"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "true" ]
}

#
# XSPEC_HTML_REPORT_THEME (CLI)
#

@test "invoking xspec with non-default report-theme for result report HTML file" {
    export XSPEC_HTML_REPORT_THEME="whiteblack"
    myrun ../bin/xspec.sh "${PWD}/../tutorial/escape-for-regex.xspec"
    [ "$status" -eq 0 ]

    myrun java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${TEST_DIR}/escape-for-regex-result.html" \
        -xsl:check-html-css.xsl \
        STYLE-CONTAINS="test-report-colors-whiteblack.css"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "true" ]
}

@test "invoking xspec with non-default report-theme for coverage report HTML file" {
    if [ -z "${XSLT_SUPPORTS_COVERAGE}" ]; then
        skip "XSLT_SUPPORTS_COVERAGE is not defined"
    fi

    export XSPEC_HTML_REPORT_THEME="whiteblack"
    myrun ../bin/xspec.sh -c "${PWD}/../tutorial/coverage/demo.xspec"
    [ "$status" -eq 0 ]

    myrun java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${TEST_DIR}/demo-coverage.html" \
        -xsl:check-html-css.xsl \
        STYLE-CONTAINS="test-report-colors-whiteblack.css"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "true" ]
}

#
# report-css-uri
#

@test "report-css-uri for HTML report file" {
    ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dxspec.fail=false \
        -Dxspec.result.html.css="${PWD}/check-html-css.css" \
        -Dxspec.xml="${PWD}/../tutorial/escape-for-regex.xspec"

    myrun java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${TEST_DIR}/escape-for-regex-result.html" \
        -xsl:check-html-css.xsl \
        STYLE-CONTAINS="This CSS file is for testing report-css-uri parameter"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "true" ]
}

@test "report-css-uri for coverage report HTML file" {
    if [ -z "${XSLT_SUPPORTS_COVERAGE}" ]; then
        skip "XSLT_SUPPORTS_COVERAGE is not defined"
    fi

    ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dxspec.coverage.enabled=true \
        -Dxspec.coverage.html.css="${PWD}/check-html-css.css" \
        -Dxspec.xml="${PWD}/../tutorial/coverage/demo.xspec"

    myrun java -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -s:"${TEST_DIR}/demo-coverage.html" \
        -xsl:check-html-css.xsl \
        STYLE-CONTAINS="This CSS file is for testing report-css-uri parameter"
    [ "$status" -eq 0 ]
    [ "${lines[0]}" = "true" ]
}

#
# #522
#

@test "Error message when source is not XSpec #522" {
    myrun ../bin/xspec.sh do-nothing.xsl
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR: Source document is not XSpec. /x:description is missing. Supplied source has /xsl:stylesheet instead." ]
}

#
# Missing @stylesheet, @query, @schematron
#
#     Use no-prefix*.xspec to test the element name in the error message
#

@test "Error message when @stylesheet is missing" {
    myrun ../bin/xspec.sh no-prefix_schematron.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in Q{http://www.jenitennison.com/xslt/xspec}description: Missing @stylesheet." ]
}

@test "Error message when @query is missing" {
    myrun ../bin/xspec.sh -q no-prefix_schematron.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in Q{http://www.jenitennison.com/xslt/xspec}description: Missing @query." ]
}

@test "Error message when @schematron is missing" {
    myrun ../bin/xspec.sh -s no-prefix.xspec
    [ "$status" -eq 1 ]
    [ "${lines[4]}" = "ERROR in Q{http://www.jenitennison.com/xslt/xspec}description: Missing @schematron." ]
}

#
# x:param in XSpec namespace
#

@test "Error on x:param in XSpec namespace (x:context/x:param with lexical QName)" {
    myrun ../bin/xspec.sh reserved-vardecl-name/param/context-param_lexical-qname.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:param (named u:context-param) (under 'x:context/x:param/@name has lexical QName in XSpec namespace'): Name u:context-param must not use the XSpec namespace." ]
}

@test "Error on x:param in XSpec namespace (x:description/x:param with URIQualifiedName)" {
    myrun ../bin/xspec.sh reserved-vardecl-name/param/description-param_uqname.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:param (named Q{http://www.jenitennison.com/xslt/xspec}description-param): Name Q{http://www.jenitennison.com/xslt/xspec}description-param must not use the XSpec namespace." ]
}

@test "Error on x:param in XSpec namespace (function x:param with lexical QName)" {
    myrun ../bin/xspec.sh reserved-vardecl-name/param/function-param_lexical-qname.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:param (named u:function-param) (under 'x:call[@function]/x:param/@name has lexical QName in XSpec namespace'): Name u:function-param must not use the XSpec namespace." ]
}

@test "Error on x:param in XSpec namespace (template-call x:param with URIQualifiedName)" {
    myrun ../bin/xspec.sh reserved-vardecl-name/param/template-call-param_uqname.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:param (named Q{http://www.jenitennison.com/xslt/xspec}template-call-param) (under 'x:call[@template]/x:param/@name has URIQualifiedName in XSpec namespace'): Name Q{http://www.jenitennison.com/xslt/xspec}template-call-param must not use the XSpec namespace." ]
}

#
# x:variable in XSpec namespace
#

@test "Error on x:variable in XSpec namespace (global x:variable with lexical QName)" {
    myrun ../bin/xspec.sh reserved-vardecl-name/variable/global-variable_lexical-qname.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:variable (named u:global-variable): Name u:global-variable must not use the XSpec namespace." ]
}

@test "Error on x:variable in XSpec namespace (local x:variable with URIQualifiedName)" {
    myrun ../bin/xspec.sh reserved-vardecl-name/variable/local-variable_uqname.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:variable (named Q{http://www.jenitennison.com/xslt/xspec}local-variable) (under 'x:scenario/x:variable/@name has URIQualifiedName in XSpec namespace'): Name Q{http://www.jenitennison.com/xslt/xspec}local-variable must not use the XSpec namespace." ]
}

#
# x:param and x:variable should be evaluated only once
#

@test "x:param should be evaluated only once" {
    myrun ../bin/xspec.sh ../tutorial/under-the-hood/compilation-params-scope.xspec
    [ "$status" -eq 0 ]
    [ "${lines[6]}" = "Running Tests..." ]
    assert_regex "${lines[7]}" '^Testing with SAXON '
    [ "${lines[8]}" = "outer scenario" ]
    [ "${lines[9]}" = "* [1]: xs:string: value-2" ]
    [ "${lines[10]}" = "..inner scenario" ]
    [ "${lines[11]}" = "* [1]: xs:string: value-3" ]
    [ "${lines[12]}" = "* [1]: xs:string: value-1" ]
    [ "${lines[13]}" = "1st expect" ]
    [ "${lines[14]}" = "" ]
    [ "${lines[15]}" = "Formatting Report..." ]
}

@test "x:variable should be evaluated only once (XSLT)" {
    ant_log="${work_dir}/ant.log"

    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -logfile "${ant_log}" \
        -Dxspec.xml="${PWD}/../tutorial/under-the-hood/compilation-variables-scope.xspec"
    [ "$status" -eq 0 ]

    myrun grep -F "* [1]: xs:string: value-" "${ant_log}"
    [ "${#lines[@]}" = "5" ]
    [ "${lines[0]}" = "     [java] * [1]: xs:string: value-2" ]
    [ "${lines[1]}" = "     [java] * [1]: xs:string: value-3" ]
    [ "${lines[2]}" = "     [java] * [1]: xs:string: value-4" ]
    [ "${lines[3]}" = "     [java] * [1]: xs:string: value-1" ]
    [ "${lines[4]}" = "     [java] * [1]: xs:string: value-5" ]
}

@test "x:variable should be evaluated only once (XQuery)" {
    myrun ../bin/xspec.sh -q ../tutorial/under-the-hood/compilation-variables-scope.xspec
    [ "$status" -eq 0 ]
    [ "${lines[6]}" = "Running Tests..." ]
    # regular expressions use bracketed choice to accommodate Saxon and BaseX
    assert_regex "${lines[7]}" '.*value-[21]'
    assert_regex "${lines[8]}" '.*value-[32]'
    assert_regex "${lines[9]}" '.*value-[43]'
    assert_regex "${lines[10]}" '.*value-[14]'
    assert_regex "${lines[11]}" '.*value-5'
    [ "${lines[12]}" = "" ]
    [ "${lines[13]}" = "Formatting Report..." ]
}

#
# Deprecated Saxon version
#

@test "Deprecated Saxon version" {
    myrun ../bin/xspec.sh ../tutorial/escape-for-regex.xspec
    [ "$status" -eq 0 ]

    if [ "${SAXON_VERSION:0:3}" = "11." ]; then
        [ "${lines[4]}" = "WARNING: Saxon version 11 or earlier is not supported." ]
    elif [ "${SAXON_VERSION:0:4}" = "12.3" ]; then
        [ "${lines[4]}" = "WARNING: Saxon version 12.3 or earlier is not recommended. Consider migrating to Saxon 12.4 or later." ]
    else
        [ "${lines[4]}" = "Checking for deprecated Saxon versions: Passed" ]
    fi

    [ "${lines[6]}" = "Running Tests..." ]
    assert_regex "${lines[7]}" '^Testing with SAXON [EHP]E [1-9][0-9]*\.[0-9][0-9]*'
}

#
# No warning on Ant
#

@test "No warning on Ant (XSLT) #633" {
    if [ "${SAXON_VERSION:0:3}" = "11." ]; then
        skip "Always expect a deprecation warning on Saxon 11"
    fi
    if [ "${SAXON_VERSION:0:4}" = "12.3" ]; then
        skip "Always expect a deprecation warning on Saxon 12.3"
    fi

    ant_log="${work_dir}/ant.log"

    ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -logfile "${ant_log}" \
        -verbose \
        -Dtest.type=t \
        -Dxspec.xml="${PWD}/xspec-uri.xspec"
    [ -f "${ant_log}" ]

    myrun grep -F -i "warning" "${ant_log}"
    [ "$status" -eq 1 ]
}

@test "No warning on Ant (XQuery) #633" {
    if [ "${SAXON_VERSION:0:3}" = "11." ]; then
        skip "Always expect a deprecation warning on Saxon 11"
    fi
    if [ "${SAXON_VERSION:0:4}" = "12.3" ]; then
        skip "Always expect a deprecation warning on Saxon 12.3"
    fi

    ant_log="${work_dir}/ant.log"

    ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -logfile "${ant_log}" \
        -verbose \
        -Dxspec.xquery.processor="${XQUERY_PROCESSOR}" \
        -Dxspec.basex.classpath="${BASEX_JAR}" \
        -Dtest.type=q \
        -Dxspec.xml="${PWD}/xspec-uri.xspec"
    [ -f "${ant_log}" ]

    myrun grep -F -i "warning" "${ant_log}"
    [ "$status" -eq 1 ]
}

@test "No warning on Ant (Schematron) #633" {
    if [ "${SAXON_VERSION:0:3}" = "11." ]; then
        skip "Always expect a deprecation warning on Saxon 11"
    fi
    if [ "${SAXON_VERSION:0:4}" = "12.3" ]; then
        skip "Always expect a deprecation warning on Saxon 12.3"
    fi

    ant_log="${work_dir}/ant.log"

    ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -logfile "${ant_log}" \
        -verbose \
        -Dtest.type=s \
        -Dxspec.xml="${PWD}/xspec-uri.xspec"
    [ -f "${ant_log}" ]

    myrun grep -F -i "warning" "${ant_log}"
    [ "$status" -eq 1 ]
}

#
# @catch should not catch error outside SUT
#

@test "@catch should not catch error outside SUT (XSLT)" {
    myrun ../bin/xspec.sh catch/compiler-error.xspec
    [ "$status" -eq 1 ]
    assert_regex "${lines[5]}" '^ERROR in x:scenario '
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]

    myrun ../bin/xspec.sh catch/error-in-context-avt-for-template-call.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  error-code-of-my-context-avt-for-template-call[: ] Error signalled '
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../bin/xspec.sh catch/error-in-context-param-for-matching-template.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  error-code-of-my-context-param-for-matching-template[: ] Error signalled '
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../bin/xspec.sh catch/error-in-function-call-param.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  error-code-of-my-function-call-param[: ] Error signalled '
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../bin/xspec.sh catch/error-in-template-call-param.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  error-code-of-my-template-call-param[: ] Error signalled '
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../bin/xspec.sh catch/error-in-variable.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  error-code-of-my-variable[: ] Error signalled '
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../bin/xspec.sh catch/static-error-in-compiled-test.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" 'XPST0017[: ]'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "@catch should not catch error outside SUT (XQuery)" {
    myrun ../bin/xspec.sh -q catch/compiler-error.xspec
    [ "$status" -ne 0 ]
    assert_regex "${lines[5]}" '^ERROR in x:scenario '

    myrun ../bin/xspec.sh -q catch/error-in-function-call-param.xspec
    [ "$status" -ne 0 ]
    assert_regex "${output}" $'\n''.*error-code-of-my-function-call-param.*on error\(\)'

    myrun ../bin/xspec.sh -q catch/error-in-variable.xspec
    [ "$status" -ne 0 ]
    assert_regex "${output}" $'\n''.*error-code-of-my-variable.*on error\(\)'

    myrun ../bin/xspec.sh -q catch/static-error-in-compiled-test.xspec
    [ "$status" -ne 0 ]
    assert_regex "${output}" '.*XPST0017.*'
}

#
# Error in SUT should not be caught by default
#

@test "Error in SUT should not be caught by default (XSLT)" {
    myrun ../bin/xspec.sh catch/no-by-default.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  my-error-code[: ] Error signalled '
}

@test "Error in SUT should not be caught by default (XQuery)" {
    myrun ../bin/xspec.sh -q catch/no-by-default.xspec
    [ "$status" -ne 0 ]
    assert_regex "${output}" $'\n''.*my-error-code.*on error\(\)'
}

#
# Importing Ant build file
#

@test "Importing Ant build file" {
    myrun ant \
        -buildfile ant-import/build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dxspec.xml="${PWD}/../tutorial/escape-for-regex.xspec"
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 15]}" = "     [xslt] passed: 5 / pending: 0 / failed: 1 / total: 6" ]
    [ "${lines[${#lines[@]} - 8]}" = "     [echo] Target overridden!" ]
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]
}

#
# #655
#

@test "Trace listener should not hardcode output dir #655" {
    if [ -z "${XSLT_SUPPORTS_COVERAGE}" ]; then
        skip "XSLT_SUPPORTS_COVERAGE is not defined"
    fi

    # TEST_DIR should not contain "xspec"
    export "TEST_DIR=/tmp/XSpec-655 ${RANDOM}"

    ../bin/xspec.sh -c ../tutorial/coverage/demo.xspec

    myrun grep -F "<pre class=" "${TEST_DIR}/demo-coverage.html"
    [ "$status" -eq 0 ]
    [ "${#lines[@]}" = "2" ]

    rm -r "${TEST_DIR}"
}

#
# x:like errors
#

@test "x:like error (scenario not found)" {
    myrun ../bin/xspec.sh like/none.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:like (labeled 'none') (under 'no scenario matched'): Scenario not found." ]
}

@test "x:like error (multiple scenarios)" {
    myrun ../bin/xspec.sh like/multiple.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:like (labeled 'shared scenario') (under 'multiple scenarios matched'): 2 scenarios found with same label." ]
}

@test "x:like error (infinite loop)" {
    myrun ../bin/xspec.sh like/loop.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:like (labeled 'parent scenario') (under 'parent scenario this scenario'): Reference to ancestor scenario creates infinite loop." ]
}

#
# Override ID generation templates
#

@test "Override ID generation (XSLT)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dxspec.xslt.compiler.xsl="${PWD}/override-id/compile-xslt-tests.xsl" \
        -Dxspec.fail=false \
        -Dxspec.xml="${PWD}/../tutorial/escape-for-regex.xspec"
    [ "$status" -eq 0 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 5 / pending: 0 / failed: 1 / total: 6'$'\n'
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]

    myrun cat "${TEST_DIR}/escape-for-regex-compiled.xsl"
    assert_regex "${output}" '.+Q\{http://www.jenitennison.com/xslt/xspec\}overridden-xslt-scenario-id-'
    assert_regex "${output}" '.+Q\{http://www.jenitennison.com/xslt/xspec\}overridden-xslt-expect-id'
}

@test "Override ID generation (XQuery)" {
    myrun ant \
        -buildfile ../build.xml \
        -lib "${SAXON_ANT_LIB}" \
        -Dtest.type=q \
        -Dxspec.xquery.processor="${XQUERY_PROCESSOR}" \
        -Dxspec.basex.classpath="${BASEX_JAR}" \
        -Dxspec.xquery.compiler.xsl="${PWD}/override-id/compile-xquery-tests.xsl" \
        -Dxspec.xml="${PWD}/../tutorial/xquery-tutorial.xspec"
    [ "$status" -eq 0 ]
    assert_regex "${output}" $'\n''     \[xslt\] passed: 1 / pending: 0 / failed: 0 / total: 1'$'\n'
    [ "${lines[${#lines[@]} - 2]}" = "BUILD SUCCESSFUL" ]

    myrun cat "${TEST_DIR}/xquery-tutorial-compiled.xq"
    assert_regex "${output}" $'\n''declare function local:overridden-xquery-scenario-id-'
    assert_regex "${output}" $'\n''declare function local:overridden-xquery-expect-id-'
}

#
# Custom HTML reporter (CLI)
#
#     Ant is tested by XSPEC_HOME/test/end-to-end/cases/format-xspec-report-folding.xspec
#

@test "Custom HTML reporter (CLI)" {
    export HTML_REPORTER_XSL=format-xspec-report-messaging.xsl
    myrun ../bin/xspec.sh ../tutorial/escape-for-regex.xspec
    [ "$status" -eq 0 ]
    assert_regex "${output}" $'\n''--- Actual Result ---'$'\n'
    assert_regex "${output}" $'\n''--- Expected Result ---'$'\n'
}

#
# Custom coverage reporter (CLI)
#
#     Ant is tested by XSPEC_HOME/test/end-to-end/cases/custom-coverage-report.xspec
#

@test "Custom coverage reporter (CLI)" {
    if [ -z "${XSLT_SUPPORTS_COVERAGE}" ]; then
        skip "XSLT_SUPPORTS_COVERAGE is not defined"
    fi

    export COVERAGE_REPORTER_XSL=custom-coverage-report.xsl
    ../bin/xspec.sh -c ../tutorial/coverage/demo.xspec

    myrun cat "${TEST_DIR}/demo-coverage.html"
    assert_regex "${output}" '.+--Customized coverage report--.+'
}

#
# Broken x:import
#

@test "x:import with unreachable @href" {
    myrun ../bin/xspec.sh import/file-not-found.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  FODC0002[: ] I/O error reported by XML parser processing'$'\n'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "x:import without @href" {
    myrun ../bin/xspec.sh import/no-href.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  XPDY0050[: ] An empty sequence is not allowed as the value in '\''treat as'\'' expression'$'\n'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

#
# Error message from x:compile-scenario template (XSLT)
#

@test "x:context with both @href and content" {
    myrun ../bin/xspec.sh error-compiling-scenario/context-both-href-and-content.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('x:context with both @href and content'): Can't set the context document using both the href attribute and the content of the x:context element" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "x:call with both @function and @template" {
    myrun ../bin/xspec.sh error-compiling-scenario/call-both-function-and-template.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('x:call with both @function and @template'): Can't call a function and a template at the same time" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "x:call with neither @function nor @template" {
    myrun ../bin/xspec.sh error-compiling-scenario/call-neither-function-nor-template.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('x:call with neither @function nor @template, not even through inheritance'): x:call must specify a function or template to call" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "x:call[@function] with x:context" {
    myrun ../bin/xspec.sh error-compiling-scenario/function-with-context.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('x:call[@function] with x:context'): Setting a context for calling a function is supported only when /x:description has @run-as='external'." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "x:expect without action (XSLT)" {
    myrun ../bin/xspec.sh error-compiling-scenario/expect-without-action.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('x:expect without action'): x:expect is present without x:call or x:context" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "x:expect without action (Schematron via XSLT)" {
    myrun ../bin/xspec.sh -s error-compiling-scenario/schematron_no-context.xspec
    [ "$status" -ne 0 ]
    [ "${lines[10]}" = "ERROR in x:scenario ('No x:context'): Verification element is present without x:context" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

#
# Error message from x:compile-scenario template (XQuery)
#

@test "x:context (XQuery)" {
    myrun ../bin/xspec.sh -q error-compiling-scenario/xquery_context.xspec
    [ "$status" -ne 0 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('x:context'): x:context not supported for XQuery" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "x:call/@template (XQuery)" {
    myrun ../bin/xspec.sh -q error-compiling-scenario/xquery_template-call.xspec
    [ "$status" -ne 0 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('x:call/@template'): x:call/@template not supported for XQuery" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "No x:call (XQuery)" {
    myrun ../bin/xspec.sh -q error-compiling-scenario/xquery_no-call.xspec
    [ "$status" -ne 0 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('No x:call'): x:expect is present without x:call" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "No x:context (Schematron via XQS)" {
    myrun ../bin/xspec.sh -s error-compiling-scenario/schematron-xqs_no-context.xspec
    [ "$status" -ne 0 ]
    [ "${lines[8]}" = "ERROR in x:scenario ('No x:context'): Verification element is present without x:context" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

#
# $x:saxon-config is not a Saxon config
#

@test "\$x:saxon-config is not a Saxon config" {
    myrun ../bin/xspec.sh x-saxon-config/test.xspec
    [ "$status" -eq 1 ]
    [ "${lines[9]}" = "ERROR: \$Q{http://www.jenitennison.com/xslt/xspec}saxon-config does not appear to be a Saxon configuration" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

#
# Duplicate param name
#

@test "Duplicate function-call param name (XSLT)" {
    myrun ../bin/xspec.sh dup-param-name/function-call.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('Multiple instances of function-param (i.e. //x:call[@function]/x:param) of the same name'): Duplicate parameter name, Q{}left, used in x:call." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Duplicate function-call param name (XQuery)" {
    myrun ../bin/xspec.sh -q dup-param-name/function-call.xspec
    [ "$status" -ne 0 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('Multiple instances of function-param (i.e. //x:call[@function]/x:param) of the same name'): Duplicate parameter name, Q{}left, used in x:call." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Duplicate context param name" {
    myrun ../bin/xspec.sh dup-param-name/context.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('Multiple instances of context template-param (i.e. //x:context/x:param) of the same name'): Duplicate parameter name, Q{}left, used in x:context." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Duplicate template-call param name" {
    myrun ../bin/xspec.sh dup-param-name/template-call.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('Multiple instances of template-call template-param (i.e. //x:call[@template]/x:param) of the same name'): Duplicate parameter name, Q{}left, used in x:call." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

#
# Calling function stored in variable not allowed
#

@test "Calling function stored in variable not allowed (XSLT with @run-as=external)" {
    myrun ../bin/xspec.sh -t call-disallowed/external_function-in-variable.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:call (under 'Calling 1-parameter function stored in a variable'): Calling a variable stored in a function is not supported when /x:description has @run-as='external'." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

#
# Static param not allowed
#

@test "Static param not allowed (XSLT without @run-as=external)" {
    myrun ../bin/xspec.sh param-disallowed/description-param/static-param/stylesheet.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:param (named p): Enabling @static is supported only when /x:description has @run-as='external'." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Static param not allowed (Schematron)" {
    myrun ../bin/xspec.sh -s param-disallowed/description-param/static-param/schematron.xspec
    [ "$status" -eq 1 ]
    [ "${lines[4]}" = "ERROR in x:param (named p): Enabling @static is not supported for Schematron." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error converting Schematron into XSLT" ]
}

#
# Description param not allowed
#

@test "Description param not allowed (XQuery)" {
    myrun ../bin/xspec.sh -q param-disallowed/description-param/query.xspec
    [ "$status" -ne 0 ]
    [ "${lines[5]}" = "ERROR in x:param (named p): Q{http://www.jenitennison.com/xslt/xspec}description has x:param, which is not supported for XQuery." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

#
# Scenario param not allowed
#

@test "Scenario param not allowed (XSLT without @run-as=external)" {
    myrun ../bin/xspec.sh param-disallowed/scenario-param/stylesheet.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:param (named p) (under 'x:scenario/child::x:param'): x:scenario has x:param, which is supported only when /Q{http://www.jenitennison.com/xslt/xspec}description has @run-as='external'." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Scenario param not allowed (XQuery)" {
    myrun ../bin/xspec.sh -q param-disallowed/scenario-param/query.xspec
    [ "$status" -ne 0 ]
    [ "${lines[5]}" = "ERROR in x:param (named p) (under 'x:scenario/child::x:param'): Q{http://www.jenitennison.com/xslt/xspec}scenario has x:param, which is not supported for XQuery." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Scenario param not allowed (Schematron without @run-as=external)" {
    myrun ../bin/xspec.sh -s param-disallowed/scenario-param/schematron.xspec
    [ "$status" -eq 1 ]
    [ "${lines[10]}" = "ERROR in x:param (named p) (under 'x:scenario/child::x:param'): x:scenario has x:param, which is supported only when /Q{http://www.jenitennison.com/xslt/xspec}description has @run-as='external'." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

#
# x:param conflicting with another variable declaration
#

@test "Description x:param conflicting with x:param" {
    myrun ../bin/xspec.sh conflicting-vardecl/description-param/param.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:param (named Q{http://example.org/ns/my}foo): Name conflicts with x:param (named my:foo)" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Description x:param conflicting with x:variable" {
    myrun ../bin/xspec.sh conflicting-vardecl/description-param/variable.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:param (named my:foo): Name conflicts with x:variable (named Q{http://example.org/ns/my}foo)" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Scenario x:param conflicting with ancestor scenario x:variable" {
    myrun ../bin/xspec.sh conflicting-vardecl/scenario-param/ancestor-scenario-variable.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:param (named my:foo) (under 'scenario with child::x:variable in-between scenario scenario with child::x:param'): Name conflicts with x:variable (named my:foo)" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Scenario x:param conflicting with description x:variable" {
    myrun ../bin/xspec.sh conflicting-vardecl/scenario-param/description-variable.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:param (named my:foo) (under 'x:scenario/x:param'): Name conflicts with x:variable (named Q{http://example.org/ns/my}foo)" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Scenario x:param conflicting with preceding-sibling x:variable" {
    myrun ../bin/xspec.sh conflicting-vardecl/scenario-param/preceding-sibling-variable.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:param (named my2:foo) (under 'x:scenario/x:param'): Name conflicts with x:variable (named my1:foo)" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

#
# x:variable conflicting with another variable declaration
#

@test "Description x:variable conflicting with x:param" {
    myrun ../bin/xspec.sh conflicting-vardecl/description-variable/param.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:variable (named Q{http://example.org/ns/my}foo): Name conflicts with x:param (named my:foo)" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Description x:variable conflicting with x:variable" {
    myrun ../bin/xspec.sh conflicting-vardecl/description-variable/variable.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:variable (named my:foo): Name conflicts with x:variable (named Q{http://example.org/ns/my}foo)" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Scenario x:variable conflicting with ancestor scenario x:param" {
    myrun ../bin/xspec.sh conflicting-vardecl/scenario-variable/ancestor-scenario-param.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:variable (named my:foo) (under 'scenario with child::x:param in-between scenario scenario with child::x:variable'): Name conflicts with x:param (named my:foo)" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Scenario x:variable conflicting with description x:param" {
    myrun ../bin/xspec.sh conflicting-vardecl/scenario-variable/description-param.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:variable (named my:foo) (under 'x:scenario/x:variable'): Name conflicts with x:param (named Q{http://example.org/ns/my}foo)" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Scenario x:variable conflicting with preceding-sibling x:param" {
    myrun ../bin/xspec.sh conflicting-vardecl/scenario-variable/preceding-sibling-param.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:variable (named my2:foo) (under 'x:scenario/x:variable'): Name conflicts with x:param (named my1:foo)" ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

#
# Duplicate @position
#

@test "Duplicate @position (XSLT)" {
    myrun ../bin/xspec.sh bad-position/duplicate.xspec
    [ "$status" -eq 1 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('Multiple instances of function-param (i.e. //x:call[@function]/x:param) of the same position'): Duplicate parameter position, 1, used in x:call." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Duplicate @position (XQuery)" {
    myrun ../bin/xspec.sh -q bad-position/duplicate.xspec
    [ "$status" -ne 0 ]
    [ "${lines[5]}" = "ERROR in x:scenario ('Multiple instances of function-param (i.e. //x:call[@function]/x:param) of the same position'): Duplicate parameter position, 1, used in x:call." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

#
# Too large @position
#

@test "Too large @position (first) (XSLT)" {
    myrun ../bin/xspec.sh bad-position/too-large_first.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''ERROR in x:scenario \('\''.+'\''\): Too large parameter position, 5, used in x:call\.'$'\n'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Too large @position (first) (XQuery)" {
    myrun ../bin/xspec.sh -q bad-position/too-large_first.xspec
    [ "$status" -ne 0 ]
    assert_regex "${output}" $'\n''ERROR in x:scenario \('\''.+'\''\): Too large parameter position, 5, used in x:call\.'$'\n'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Too large @position (last) (XSLT)" {
    myrun ../bin/xspec.sh bad-position/too-large_last.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''ERROR in x:scenario \('\''.+'\''\): Too large parameter position, 5, used in x:call\.'$'\n'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

@test "Too large @position (last) (XQuery)" {
    myrun ../bin/xspec.sh -q bad-position/too-large_last.xspec
    [ "$status" -ne 0 ]
    assert_regex "${output}" $'\n''ERROR in x:scenario \('\''.+'\''\): Too large parameter position, 5, used in x:call\.'$'\n'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error compiling the test suite" ]
}

#
# Warn when a named template scenario has a context mode or parameter
#

@test "Warning when x:call[@template] ignores x:context/@mode" {
    myrun ../bin/xspec.sh context-mode-ignored.xspec
    [ "$status" -eq 0 ]
    [ "${lines[5]}" = "WARNING in x:scenario ('With x:context[@mode] and x:call[@template]'): x:context/@mode will have no effect on x:call" ]
}

@test "Warning when x:call[@template] ignores x:context/x:param" {
    myrun ../bin/xspec.sh context-param.xspec
    [ "$status" -eq 0 ]
    [ "${lines[5]}" = "WARNING in x:scenario ('When x:context has x:param and another child node, setting up the context excludes x:param from the context nodes. So... When a template is called,'): x:context/x:param will have no effect on x:call" ]
}

#
# Message for pending
#

@test "Message for pending" {
    myrun ../bin/xspec.sh end-to-end/cases/pending.xspec
    [ "$status" -eq 0 ]
    assert_regex "${lines[7]}" '^Testing with SAXON '
    [ "${lines[8]}" = "Test pending features (x:pending and @pending)" ]
    [ "${lines[9]}" = "..a non-pending Success scenario alongside a pending scenario" ]
    [ "${lines[10]}" = "must execute the test and return Success" ]
    [ "${lines[11]}" = "..a non-pending Failure scenario alongside a pending scenario" ]
    [ "${lines[12]}" = "must execute the test and return Failure" ]
    [ "${lines[13]}" = "      FAILED" ]
    [ "${lines[14]}" = "PENDING: (testing x:pending) a Success scenario in x:pending must be Pending" ]
    [ "${lines[15]}" = "PENDING: (testing x:pending) it would return Success if it were not Pending" ]
    [ "${lines[16]}" = "PENDING: (testing x:pending) an erroneous scenario in x:pending must be Pending" ]
    [ "${lines[17]}" = "PENDING: (testing x:pending) it would throw an error if it were not Pending" ]
    [ "${lines[18]}" = "PENDING: a Success scenario in zero-length x:pending/@label must be Pending" ]
    [ "${lines[19]}" = "PENDING: it would return Success if it were not Pending" ]
    [ "${lines[20]}" = "PENDING: an erroneous scenario in zero-length x:pending/@label must be Pending" ]
    [ "${lines[21]}" = "PENDING: it would throw an error if it were not Pending" ]
    [ "${lines[22]}" = "PENDING: a Success scenario in zero-length x:pending/x:label must be Pending" ]
    [ "${lines[23]}" = "PENDING: it would return Success if it were not Pending" ]
    [ "${lines[24]}" = "PENDING: an erroneous scenario in zero-length x:pending/x:label must be Pending" ]
    [ "${lines[25]}" = "PENDING: it would throw an error if it were not Pending" ]
    [ "${lines[26]}" = "PENDING: a Success scenario in x:pending[empty(@label | x:label)] must be Pending" ]
    [ "${lines[27]}" = "PENDING: it would return Success if it were not Pending" ]
    [ "${lines[28]}" = "PENDING: an erroneous scenario in x:pending[empty(@label | x:label)] must be Pending" ]
    [ "${lines[29]}" = "PENDING: it would throw an error if it were not Pending" ]
    [ "${lines[30]}" = "PENDING: (testing @pending of a Success scenario) ..a Success scenario with @pending must be Pending" ]
    [ "${lines[31]}" = "PENDING: (testing @pending of a Success scenario) it would return Success if it were not Pending" ]
    [ "${lines[32]}" = "PENDING: (testing @pending of an erroneous scenario) ..an erroneous scenario with @pending must be Pending" ]
    [ "${lines[33]}" = "PENDING: (testing @pending of an erroneous scenario) it would throw an error if it were not Pending" ]
    [ "${lines[34]}" = "PENDING: ..Zero-length x:scenario/@pending" ]
    [ "${lines[35]}" = "PENDING: ..a Success scenario in zero-length @pending must be Pending" ]
    [ "${lines[36]}" = "PENDING: it would return Success if it were not Pending" ]
    [ "${lines[37]}" = "PENDING: ..an erroneous scenario in zero-length @pending must be Pending" ]
    [ "${lines[38]}" = "PENDING: it would throw an error if it were not Pending" ]
    [ "${lines[39]}" = "..a Success x:expect with @pending must be Pending" ]
    [ "${lines[40]}" = "PENDING: (testing @pending of a Success x:expect) it would call SUT and return Success if it were not Pending" ]
    [ "${lines[41]}" = "..an erroneous x:expect with @pending must be Pending" ]
    [ "${lines[42]}" = "PENDING: (testing @pending of an erroneous x:expect) it would throw an error if it were not Pending" ]
    [ "${lines[43]}" = "..a Success x:expect with zero-length @pending must be Pending" ]
    [ "${lines[44]}" = "PENDING: it would call SUT and return Success if it were not Pending" ]
    [ "${lines[45]}" = "..an erroneous x:expect with zero-length @pending must be Pending" ]
    [ "${lines[46]}" = "PENDING: it would throw an error if it were not Pending" ]
    [ "${lines[47]}" = "" ]
    [ "${lines[48]}" = "Formatting Report..." ]
    [ "${lines[49]}" = "passed: 1 / pending: 16 / failed: 1 / total: 18" ]
}

#
# @threads is not a positive integer
#

@test "@threads is zero" {
    if [ -z "${XSLT_SUPPORTS_THREADS}" ]; then
        skip "XSLT_SUPPORTS_THREADS is not defined"
    fi

    myrun ../bin/xspec.sh threads/dynamic-error/description_zero.xspec
    [ "$status" -eq 1 ]
    assert_regex "${lines[9]}" '^  FOER0000[: ] /Q\{http://www.jenitennison.com/xslt/xspec\}description\[1\]/@threads is not positive$'
}

@test "@threads contains more than one item" {
    if [ -z "${XSLT_SUPPORTS_THREADS}" ]; then
        skip "XSLT_SUPPORTS_THREADS is not defined"
    fi

    myrun ../bin/xspec.sh threads/dynamic-error/scenario_multiple.xspec
    [ "$status" -eq 1 ]
    assert_regex "${lines[10]}" '^  FOER0000[: ] /Q\{http://www.jenitennison.com/xslt/xspec\}description\[1\]/Q\{http://www.jenitennison.com/xslt/xspec\}scenario\[1\]/@threads is not an integer'
}

@test "@threads is a string" {
    if [ -z "${XSLT_SUPPORTS_THREADS}" ]; then
        skip "XSLT_SUPPORTS_THREADS is not defined"
    fi

    myrun ../bin/xspec.sh threads/dynamic-error/scenario_string.xspec
    [ "$status" -eq 1 ]
    assert_regex "${lines[10]}" '^  FOER0000[: ] /Q\{http://www.jenitennison.com/xslt/xspec\}description\[1\]/Q\{http://www.jenitennison.com/xslt/xspec\}scenario\[1\]/@threads is not an integer'
}

#
# Bad x:context when calling named template
#

@test "x:context has no attributes and no children (call-template)" {
    myrun ../bin/xspec.sh bad-context/call-template/no-attr.xspec
    [ "$status" -eq 1 ]
    [ "${lines[9]}" = "ERROR in x:context (under 'x:context has no attributes and no children'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/@href file exists, but hard-coded @select finds nothing (call-template)" {
    myrun ../bin/xspec.sh bad-context/call-template/href-constant-select.xspec
    [ "$status" -eq 1 ]
    [ "${lines[9]}" = "ERROR in x:context (under 'x:context/@href file exists, but hard-coded @select finds nothing'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/@href file exists, but hard-coded @select finds nothing, inherited (call-template)" {
    myrun ../bin/xspec.sh bad-context/call-template/href-constant-select-inherited.xspec
    [ "$status" -eq 1 ]
    [ "${lines[10]}" = "ERROR in x:scenario ('x:context/@href file exists, but hard-coded @select finds nothing, inherited without more context,'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/@href file exists, but hard-coded @select finds nothing at child level (call-template)" {
    myrun ../bin/xspec.sh bad-context/call-template/href-constant-select-inherited-augmented.xspec
    [ "$status" -eq 1 ]
    [ "${lines[10]}" = "ERROR in x:context (under 'x:context/@href file exists, but hard-coded @select finds nothing at child level'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/@href file exists, but @select computation finds nothing (call-template)" {
    myrun ../bin/xspec.sh bad-context/call-template/href-variable-select.xspec
    [ "$status" -eq 1 ]
    [ "${lines[9]}" = "ERROR in x:context (under 'x:context/@href file exists, but @select computation finds nothing'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/* exists, but hard-coded @select finds nothing (call-template)" {
    myrun ../bin/xspec.sh bad-context/call-template/child-constant-select.xspec
    [ "$status" -eq 1 ]
    [ "${lines[9]}" = "ERROR in x:context (under 'x:context/* exists, but hard-coded @select finds nothing'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/* exists, but hard-coded @select finds nothing (call-template; external)" {
    myrun ../bin/xspec.sh bad-context/call-template/external_child-constant-select.xspec
    [ "$status" -eq 1 ]
    [ "${lines[9]}" = "ERROR in x:context (under 'x:context/* exists, but hard-coded @select finds nothing'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/* exists, but @select computation finds nothing (call-template)" {
    myrun ../bin/xspec.sh bad-context/call-template/child-variable-select.xspec
    [ "$status" -eq 1 ]
    [ "${lines[9]}" = "ERROR in x:context (under 'x:context/* exists, but @select computation finds nothing'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context has no information other than @select (call-template)" {
    myrun ../bin/xspec.sh bad-context/call-template/select-only.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  XPDY0002[: ]'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/@href file does not exist (call-template)" {
    myrun ../bin/xspec.sh bad-context/call-template/href-broken.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  FODC0002[: ] I/O error reported by XML parser processing'$'\n'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

#
# Bad x:context when applying templates
#

@test "x:context has no attributes and no children (apply-templates)" {
    myrun ../bin/xspec.sh bad-context/apply-templates/no-attr.xspec
    [ "$status" -eq 1 ]
    [ "${lines[9]}" = "ERROR in x:context (under 'x:context has no attributes and no children'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/@href file exists, but hard-coded @select finds nothing (apply-templates)" {
    myrun ../bin/xspec.sh bad-context/apply-templates/href-constant-select.xspec
    [ "$status" -eq 1 ]
    [ "${lines[9]}" = "ERROR in x:context (under 'x:context/@href file exists, but hard-coded @select finds nothing'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/@href file exists, but hard-coded @select finds nothing, inherited (apply-templates)" {
    myrun ../bin/xspec.sh bad-context/apply-templates/href-constant-select-inherited.xspec
    [ "$status" -eq 1 ]
    [ "${lines[10]}" = "ERROR in x:scenario ('x:context/@href file exists, but hard-coded @select finds nothing, inherited without more context,'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/@href file exists, but hard-coded @select finds nothing at child level (apply-templates)" {
    myrun ../bin/xspec.sh bad-context/apply-templates/href-constant-select-inherited-augmented.xspec
    [ "$status" -eq 1 ]
    [ "${lines[10]}" = "ERROR in x:context (under 'x:context/@href file exists, but hard-coded @select finds nothing at child level'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/@href file exists, but @select computation finds nothing (apply-templates)" {
    myrun ../bin/xspec.sh bad-context/apply-templates/href-variable-select.xspec
    [ "$status" -eq 1 ]
    [ "${lines[9]}" = "ERROR in x:context (under 'x:context/@href file exists, but @select computation finds nothing'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/* exists, but hard-coded @select finds nothing (apply-templates)" {
    myrun ../bin/xspec.sh bad-context/apply-templates/child-constant-select.xspec
    [ "$status" -eq 1 ]
    [ "${lines[9]}" = "ERROR in x:context (under 'x:context/* exists, but hard-coded @select finds nothing'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/* exists, but hard-coded @select finds nothing (apply-templates; external)" {
    myrun ../bin/xspec.sh bad-context/apply-templates/external_child-constant-select.xspec
    [ "$status" -eq 1 ]
    [ "${lines[9]}" = "ERROR in x:context (under 'x:context/* exists, but hard-coded @select finds nothing'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/* exists, but @select computation finds nothing (apply-templates)" {
    myrun ../bin/xspec.sh bad-context/apply-templates/child-variable-select.xspec
    [ "$status" -eq 1 ]
    [ "${lines[9]}" = "ERROR in x:context (under 'x:context/* exists, but @select computation finds nothing'): Context is an empty sequence." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context has no information other than @select (apply-templates)" {
    myrun ../bin/xspec.sh bad-context/apply-templates/select-only.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  XPDY0002[: ]'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "x:context/@href file does not exist (apply-templates)" {
    myrun ../bin/xspec.sh bad-context/apply-templates/href-broken.xspec
    [ "$status" -eq 1 ]
    assert_regex "${output}" $'\n''  FODC0002[: ] I/O error reported by XML parser processing'$'\n'
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

#
# Bad Schematron @location
#

@test "@location selects an atomic value" {
    cd schematron/bad-location/atomic

    myrun ../../../../bin/xspec.sh -s expect-assert.xspec
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 3]}" = "ERROR in x:expect-assert/@location: Expression 1 should point to one node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../../../../bin/xspec.sh -s expect-not-assert.xspec
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 3]}" = "ERROR in x:expect-not-assert/@location: Expression 'str' should point to one node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../../../../bin/xspec.sh -s expect-not-report.xspec
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 3]}" = "ERROR in x:expect-not-report/@location: Expression true() should point to one node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../../../../bin/xspec.sh -s expect-report.xspec
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 3]}" = "ERROR in x:expect-report/@location: Expression xs:QName('my:foo') should point to one node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "@location selects an empty sequence" {
    cd schematron/bad-location/empty

    myrun ../../../../bin/xspec.sh -s expect-assert.xspec
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 3]}" = "ERROR in x:expect-assert/@location: Expression () should point to one node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../../../../bin/xspec.sh -s expect-not-assert.xspec
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 3]}" = "ERROR in x:expect-not-assert/@location: Expression () should point to one node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../../../../bin/xspec.sh -s expect-not-report.xspec
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 3]}" = "ERROR in x:expect-not-report/@location: Expression () should point to one node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../../../../bin/xspec.sh -s expect-report.xspec
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 3]}" = "ERROR in x:expect-report/@location: Expression () should point to one node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}

@test "@location selects 2+ nodes" {
    cd schematron/bad-location/multiple

    myrun ../../../../bin/xspec.sh -s expect-assert.xspec
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 3]}" = "ERROR in x:expect-assert/@location: Expression /descendant-or-self::node() should point to one node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../../../../bin/xspec.sh -s expect-not-assert.xspec
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 3]}" = "ERROR in x:expect-not-assert/@location: Expression /descendant-or-self::node() should point to one node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../../../../bin/xspec.sh -s expect-not-report.xspec
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 3]}" = "ERROR in x:expect-not-report/@location: Expression /descendant-or-self::node() should point to one node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]

    myrun ../../../../bin/xspec.sh -s expect-report.xspec
    [ "$status" -eq 1 ]
    [ "${lines[${#lines[@]} - 3]}" = "ERROR in x:expect-report/@location: Expression /descendant-or-self::node() should point to one node." ]
    [ "${lines[${#lines[@]} - 1]}" = "*** Error running the test suite" ]
}
