#! /bin/bash

##############################################################################
##
## This script is used to compile a test suite to XSLT, run it, format
## the report and open it in a browser.
##
## It relies on the environment variable $SAXON_HOME to be set to the
## dir Saxon has been installed to (i.e. the containing the Saxon JAR
## file), or on $SAXON_CP to be set to a full classpath containing
## Saxon (and maybe more).  The latter has precedence over the former.
##
## When running tests for Schematron via XQS, the environment variable
## BASEX_JAR must be set to the BaseX.jar file in a BaseX installation.
##
## It also uses the environment variable XSPEC_HOME.  It must be set
## to the XSpec install directory.  By default, it uses this script's
## parent dir.
##
##############################################################################

##
## utility functions #########################################################
##

usage() {
    if test -n "$1"; then
        echo "$1"
        echo
    fi
    echo "XSpec v${XSPEC_VERSION}"
    echo
    echo "Usage: xspec [-t|-q|-s|-p|-c|-j|-catalog file|-processor val|-e|-h] file"
    echo
    echo "  file           the XSpec document"
    echo "  -t             test an XSLT stylesheet (the default)"
    echo "  -q             test an XQuery module, default processor is Saxon (mutually exclusive with -t, -s, and -p)"
    echo "  -s             test a Schematron schema (mutually exclusive with -t, -q, and -p)"
    echo "  -p             test an XProc step (mutually exclusive with -t, -q, and -s)"
    echo "  -c             output test coverage report (XSLT only)"
    echo "  -j             output JUnit report"
    echo "  -catalog file  use XML Catalog file to locate resources"
    echo "  -processor val use saxon or basex for XQuery, xmlcalabash or morganaxproc for XProc"
    echo "  -e             treat failed tests as error"
    echo "  -h             display this help message"
}

die() {
    echo
    echo "*** $*" >&2
    exit 1
}

xslt-with-pipeline() {
    PIPELINES="${TEST_DIR}/${TARGET_FILE_NAME}-pipelines.xpl"
    XPROC_CONFIG_ARG=
    if [ "${XPROC_PROCESSOR}" = "morganaxproc" ]; then
        XPROC_PIPELINE_PROPERTY=com.xml_project.morganaxproc.pipeline
        if test -n "$MORGANAXPROC_CONFIG"; then
            XPROC_CONFIG_ARG="-Dcom.xml_project.morganaxproc.config=${MORGANAXPROC_CONFIG}"
        fi
        if test -z "${MORGANAXPROC_INIT}"; then
            echo "ERROR: When XProc processor is set to 'morganaxproc', MORGANAXPROC_INIT must be set."
            exit 1
        else
            if [ "${MORGANAXPROC_INIT}" = "saxon13" ]; then
                STEP_FUNCTION_INIT_CLASS=com.xml_project.morganaxproc3.saxon13connector.RegisterXProcStepsAsFunctions
            else
                if [ "${MORGANAXPROC_INIT}" = "saxon12-3" ]; then
                    # Recognize same shortcut as for -xslt-connector documented in https://www.xml-project.com/manual/ch02.html
                    # although the fully qualified class name uses underscore, not hyphen.
                    STEP_FUNCTION_INIT_CLASS=com.xml_project.morganaxproc3.saxon12_3connector.RegisterXProcStepsAsFunctions
                else
                    # Use environment variable value directly, accommodating future classes not known to XSpec yet.
                    STEP_FUNCTION_INIT_CLASS=${MORGANAXPROC_INIT}
                fi
            fi
        fi
    else
        XPROC_PIPELINE_PROPERTY=com.xmlcalabash.pipelines
        if test -n "$XMLCALABASH_CONFIG"; then
            XPROC_CONFIG_ARG="-Dcom.xmlcalabash.configuration=${XMLCALABASH_CONFIG}"
        fi
        STEP_FUNCTION_INIT_CLASS=com.xmlcalabash.api.RegisterSaxonFunctions
    fi

    xslt \
        -s:"$XSPEC" \
        -xsl:"$XSPEC_HOME/src/compiler/xproc/in-scope-steps/generate-xproc-imports.xsl" \
        -o:"${PIPELINES}"
    java \
        -Dxspec.coverage.ignore="${TEST_DIR}" \
        -Dxspec.coverage.xml="${COVERAGE_XML}" \
        -Dxspec.home="${XSPEC_HOME}" \
        -Dxspec.xspecfile="${XSPEC}" \
        -D${XPROC_PIPELINE_PROPERTY}="${PIPELINES}" \
        ${XPROC_CONFIG_ARG:+"$XPROC_CONFIG_ARG"} \
        -cp "${SAXON_CP}" net.sf.saxon.Transform \
        -init:"${STEP_FUNCTION_INIT_CLASS}" \
        ${CATALOG:+"$CATALOG"} "$@"
}
xslt() {
    java \
        -Dxspec.coverage.ignore="${TEST_DIR}" \
        -Dxspec.coverage.xml="${COVERAGE_XML}" \
        -Dxspec.home="${XSPEC_HOME}" \
        -Dxspec.xspecfile="${XSPEC}" \
        -cp "$CP" net.sf.saxon.Transform ${CATALOG:+"$CATALOG"} "$@"
}
xquery() {
    java -cp "$CP" net.sf.saxon.Query ${CATALOG:+"$CATALOG"} "$@"
}

basex() {
    # BaseX dir
    basex_home=$(dirname -- "${BASEX_JAR}")
    "${basex_home}/bin/basex" "$@"
}

classify_and_process_schematron() {
    # stylesheet output should be xslt or xquery
    if xslt -s:"$XSPEC" -xsl:"$XSPEC_HOME/src/schematron/get-query-binding.xsl" -it | grep "xquery" > /dev/null 2>&1; then
        preprocess_schematron-xqs
        XSLT=
    else
        preprocess_schematron
    fi
}

preprocess_schematron-xqs() {
    SCH_PREPROCESSED_XSPEC="${TEST_DIR}/${TARGET_FILE_NAME}-sch-preprocessed.xspec"
    if test -z "${XQS_HOME_URI}"; then
        XQS_HOME_URI="../../lib/XQS/"
    fi
    echo
    echo "Converting Schematron XSpec into XQuery XSpec..."
    xslt -o:"${SCH_PREPROCESSED_XSPEC}" \
        -s:"${XSPEC}" \
        -xsl:"${XSPEC_HOME}/src/schematron/schut-to-xspec.xsl" \
        stylesheet-uri="irrelevant for XQS but make it nonempty" \
        sch-impl-name="xqs" \
        xqs-home="${XQS_HOME_URI}" \
        || die "Error converting Schematron XSpec into XQuery XSpec"
    XSPEC="${SCH_PREPROCESSED_XSPEC}"

    echo
}

preprocess_schematron() {
    SCH_PREPROCESSED_XSPEC="${TEST_DIR}/${TARGET_FILE_NAME}-sch-preprocessed.xspec"
    SCH_PREPROCESSED_XSL="${TEST_DIR}/${TARGET_FILE_NAME}-sch-preprocessed.xsl"

    SCHUT_TO_XSLT_PARAMS=()
    unset SCHUT_TO_XSPEC_COMPAT
    if [ -n "${SCHEMATRON_XSLT_INCLUDE}" ]; then
        if [ "${SCHEMATRON_XSLT_INCLUDE}" = "#none" ]; then
            SCHUT_TO_XSLT_PARAMS+=("STEP1-PREPROCESSOR-URI=${SCHEMATRON_XSLT_INCLUDE}")
        else
            SCHUT_TO_XSLT_PARAMS+=("+STEP1-PREPROCESSOR-DOC=${SCHEMATRON_XSLT_INCLUDE}")
        fi
    fi
    if [ -n "${SCHEMATRON_XSLT_EXPAND}" ]; then
        if [ "${SCHEMATRON_XSLT_EXPAND}" = "#none" ]; then
            SCHUT_TO_XSLT_PARAMS+=("STEP2-PREPROCESSOR-URI=${SCHEMATRON_XSLT_EXPAND}")
        else
            SCHUT_TO_XSLT_PARAMS+=("+STEP2-PREPROCESSOR-DOC=${SCHEMATRON_XSLT_EXPAND}")
        fi
    fi
    if [ -n "${SCHEMATRON_XSLT_COMPILE}" ]; then
        SCHUT_TO_XSLT_PARAMS+=("+STEP3-PREPROCESSOR-DOC=${SCHEMATRON_XSLT_COMPILE}")
        SCHUT_TO_XSPEC_COMPAT="skeleton-schxslt-compatibility=true"
        echo "WARNING: SCHEMATRON_XSLT_COMPILE variable is deprecated. Consider migrating to SchXslt2."
    fi
    if [ -n "${SCHXSLT2_TRANSPILER}" ]; then
        SCHUT_TO_XSLT_PARAMS+=("+STEP3-PREPROCESSOR-DOC=${SCHXSLT2_TRANSPILER}")
    fi

    echo
    echo "Converting Schematron into XSLT..."
    xslt \
        -o:"${SCH_PREPROCESSED_XSL}" \
        -s:"${XSPEC}" \
        -xsl:"${XSPEC_HOME}/src/schematron/schut-to-xslt.xsl" \
        "${SCHUT_TO_XSLT_PARAMS[@]}" \
        || die "Error converting Schematron into XSLT"

    echo
    echo "Converting Schematron XSpec into XSLT XSpec..."
    xslt -o:"${SCH_PREPROCESSED_XSPEC}" \
        -s:"${XSPEC}" \
        -xsl:"${XSPEC_HOME}/src/schematron/schut-to-xspec.xsl" \
        +stylesheet-doc="${SCH_PREPROCESSED_XSL}" \
        ${SCHUT_TO_XSPEC_COMPAT:+"$SCHUT_TO_XSPEC_COMPAT"} \
        || die "Error converting Schematron XSpec into XSLT XSpec"
    XSPEC="${SCH_PREPROCESSED_XSPEC}"

    echo
}

##
## some variables ############################################################
##

# the command to use to open the final HTML report
#if [ $(uname) = "Darwin" ]; then
#    OPEN=open
#else
#    OPEN=see
#fi

# the classpath delimiter (aka ':', except ';' on Cygwin and MSYS)
if uname | grep -i 'cygwin\|msys' > /dev/null 2>&1; then
    CP_DELIM=";"
else
    CP_DELIM=":"
fi

# set XSPEC_HOME if it has not been set by the user (set it to the
# parent dir of this script)
if test -z "$XSPEC_HOME"; then
    XSPEC_HOME="$(cd "$(dirname "$0")" && pwd)"
    XSPEC_HOME=$(dirname "$XSPEC_HOME")
fi
# safety checks
if test \! -d "${XSPEC_HOME}"; then
    echo "ERROR: XSPEC_HOME is not a directory: ${XSPEC_HOME}"
    exit 1
fi
unset XSPEC_VERSION
XSPEC_VERSION=$(cat "${XSPEC_HOME}/src/common/VERSION")
if [ -z "${XSPEC_VERSION}" ]; then
    echo "ERROR: XSPEC_HOME seems to be corrupted: ${XSPEC_HOME}"
    exit 1
fi

unset PROCESSOR

##
## options ###################################################################
##

# Use printf instead of echo: https://stackoverflow.com/a/3657061/11853330
while printf "%s\n" "$1" | grep -- ^- > /dev/null 2>&1; do
    case "$1" in
        # XSLT
        -t)
            if test -n "$XQUERY"; then
                usage "-t and -q are mutually exclusive"
                exit 1
            fi
            if test -n "$SCHEMATRON"; then
                usage "-s and -t are mutually exclusive"
                exit 1
            fi
            if test -n "$XPROC"; then
                usage "-p and -t are mutually exclusive"
                exit 1
            fi
            XSLT=1
            ;;
        # XQuery
        -q)
            if test -n "$XSLT"; then
                usage "-t and -q are mutually exclusive"
                exit 1
            fi
            if test -n "$SCHEMATRON"; then
                usage "-s and -q are mutually exclusive"
                exit 1
            fi
            if test -n "$XPROC"; then
                usage "-p and -q are mutually exclusive"
                exit 1
            fi
            XQUERY=1
            ;;
        # Schematron
        -s)
            if test -n "$XQUERY"; then
                usage "-s and -q are mutually exclusive"
                exit 1
            fi
            if test -n "$XSLT"; then
                usage "-s and -t are mutually exclusive"
                exit 1
            fi
            if test -n "$XPROC"; then
                usage "-p and -s are mutually exclusive"
                exit 1
            fi
            SCHEMATRON=1
            ;;
        # XProc
        -p)
            if test -n "$XQUERY"; then
                usage "-p and -q are mutually exclusive"
                exit 1
            fi
            if test -n "$XSLT"; then
                usage "-p and -t are mutually exclusive"
                exit 1
            fi
            if test -n "$SCHEMATRON"; then
                usage "-p and -s are mutually exclusive"
                exit 1
            fi
            XPROC=1
            ;;
            # Coverage
        -c)
            COVERAGE=1
            ;;
        # JUnit report
        -j)
            JUNIT=1
            ;;
        # Catalog
        -catalog)
            shift
            XML_CATALOG="$1"
            ;;
        # Processor
        -processor)
            shift
            PROCESSOR="$1"
            ;;
        # Error on test failure
        -e)
            ERROR_ON_TEST_FAILURE=1
            ;;
        # Help!
        -h)
            usage
            exit 0
            ;;
        # Unknown option!
        -*)
            usage "Error: Unknown option: $1"
            exit 1
            ;;
    esac
    shift
done

# Coverage is only for XSLT
if [ -n "${COVERAGE}" ] && [ -n "${XQUERY}${SCHEMATRON}${XPROC}" ]; then
    usage "Coverage is supported only for XSLT"
    exit 1
fi

# SCHEMATRON_XSLT_COMPILE is for skeleton or SchXslt 1st generation.
# SCHXSLT2_TRANSPILER is for SchXslt2
if [ -n "${SCHXSLT2_TRANSPILER}" ] && [ -n "${SCHEMATRON_XSLT_COMPILE}" ]; then
    usage "SCHXSLT2_TRANSPILER and SCHEMATRON_XSLT_COMPILE are mutually exclusive"
    exit 1
fi

# set CATALOG option for Saxon if XML_CATALOG has been set
if test -n "$XML_CATALOG"; then
    CATALOG="-catalog:$XML_CATALOG"
else
    CATALOG=
fi

# set XSLT if XQuery and XProc have not been set (XSLT is the default)
if [ -z "$XQUERY" ] && [ -z "$XPROC" ]; then
    XSLT=1
fi

#
# Processor choice isn't for all languages (check after setting default to XSLT).
#
if test -n "${XPROC}"; then
    if test -n "${PROCESSOR}"; then
        # -processor has higher precedence than environment variable
        XPROC_PROCESSOR="${PROCESSOR}"
    fi
    if [ -n "${XPROC_PROCESSOR}" ] && [ "${XPROC_PROCESSOR}" != 'xmlcalabash' ] && [ "${XPROC_PROCESSOR}" != 'morganaxproc' ]; then
        usage "The value of the -processor option must be xmlcalabash or morganaxproc for XProc, but value is ${XPROC_PROCESSOR}"
        exit 1
    fi
else
    if test -n "${XQUERY}"; then
        if test -n "${PROCESSOR}"; then
            # -processor has higher precedence than environment variable
            XQUERY_PROCESSOR="${PROCESSOR}"
        fi
        if [ -n "${XQUERY_PROCESSOR}" ] && [ "${XQUERY_PROCESSOR}" != 'saxon' ] && [ "${XQUERY_PROCESSOR}" != 'basex' ]; then
            usage "The value of the -processor option must be saxon or basex for XQuery, but value is ${XQUERY_PROCESSOR}"
            exit 1
        fi
    else
        # XQUERY_PROCESSOR or XPROC_PROCESSOR is ignored for wrong test type, but -processor is an error.
        if [ -n "${PROCESSOR}" ]; then
            usage "-processor option is not supported for this test type"
            exit 1
        fi
    fi
fi

XSPEC=$1
if [ ! -f "$XSPEC" ]; then
    usage "Error: File not found."
    exit 1
fi

if [ -n "$2" ]; then
    usage "Error: Extra option: $2"
    exit 1
fi

# Set default XQuery processor, if -processor and XQUERY_PROCESSOR are missing
if [ -n "${XQUERY}" ] && [ ! -n "${PROCESSOR}" ] && [ ! -n "${XQUERY_PROCESSOR}" ]; then
    XQUERY_PROCESSOR="saxon"
fi
# If BaseX, check that BASEX_JAR is set
if [ -n "${XQUERY}" ] && [ "${XQUERY_PROCESSOR}" = 'basex' ] && [ ! -n "${BASEX_JAR}" ]; then
    die "Executing test for XQuery with BaseX requires BASEX_JAR to be defined"
fi

# set SAXON_CP (either it has been set by the user, or set it from SAXON_HOME)

unset USE_SAXON_HOME

if test -z "$SAXON_CP"; then
    if test -z "$SAXON_HOME"; then
        echo "Neither SAXON_CP nor SAXON_HOME is set."
        exit 1
    else
        USE_SAXON_HOME=1
        for f in \
            "${SAXON_HOME}"/saxon-?e-??.?*.jar; do
            [ -f "${f}" ] && SAXON_CP="${f}"
        done
    fi
fi

if [ -n "${USE_SAXON_HOME}" ]; then
    if [ -z "${SAXON_CP}" ]; then
        echo "Saxon jar cannot be found in SAXON_HOME: $SAXON_HOME"
        exit 1
    else
        if test -f "${SAXON_HOME}/xml-resolver-1.2.jar"; then
            SAXON_CP="${SAXON_CP}${CP_DELIM}${SAXON_HOME}/xml-resolver-1.2.jar"
        fi
    fi
fi

CP="${SAXON_CP}${CP_DELIM}${XSPEC_HOME}/java/"

##
## files and dirs ############################################################
##

# TEST_DIR (may be relative, may not exist)
if [ -z "$TEST_DIR" ]; then
    TEST_DIR=$(dirname "$XSPEC")/xspec
fi

TARGET_FILE_NAME=$(basename "$XSPEC" | sed 's:\.[^.]*$::')

COVERAGE_XML=$TEST_DIR/$TARGET_FILE_NAME-coverage.xml
if [ -z "${COVERAGE_HTML}" ]; then
    COVERAGE_HTML="${TEST_DIR}/${TARGET_FILE_NAME}-coverage.html"
fi
RESULT=$TEST_DIR/$TARGET_FILE_NAME-result.xml
HTML=$TEST_DIR/$TARGET_FILE_NAME-result.html
JUNIT_RESULT=$TEST_DIR/$TARGET_FILE_NAME-junit.xml
COVERAGE_CLASS=com.jenitennison.xslt.tests.XSLTCoverageTraceListener

if [ ! -d "$TEST_DIR" ]; then
    echo "Creating XSpec Directory at $TEST_DIR..."
    mkdir "$TEST_DIR"
    echo
fi

if test -n "$SCHEMATRON"; then
    classify_and_process_schematron
fi

COMPILED="${TEST_DIR}/${TARGET_FILE_NAME}-compiled"
if test -n "$XQUERY"; then
    COMPILED="${COMPILED}.xq"
else
    COMPILED="${COMPILED}.xsl"
fi

##
## compile the suite #########################################################
##

if test -n "$XSLT"; then
    COMPILE_SHEET=compile-xslt-tests.xsl
else
    if test -n "$XPROC"; then
        COMPILE_SHEET=compile-xproc-tests.xsl
    else
        COMPILE_SHEET=compile-xquery-tests.xsl
    fi
fi
echo "Creating Test Runner..."
xslt -o:"$COMPILED" -s:"$XSPEC" \
    -xsl:"$XSPEC_HOME/src/compiler/$COMPILE_SHEET" \
    processor="${PROCESSOR}" \
    || die "Error compiling the test suite"
echo

##
## run the suite #############################################################
##

# Init otherwise SC2154
saxon_custom_options_array=()
basex_custom_options_array=()

# Split options taking quotes into account (like command arguments)
# https://superuser.com/q/1066455
declare -a "saxon_custom_options_array=(${SAXON_CUSTOM_OPTIONS})"
declare -a "basex_custom_options_array=(${BASEX_CUSTOM_OPTIONS})"

echo "Running Tests..."
if test -n "$XSLT"; then
    # for XSLT or XSLT-based Schematron
    if test -n "$COVERAGE"; then
        echo "Collecting test coverage data..."
        xslt "${saxon_custom_options_array[@]}" \
            -T:$COVERAGE_CLASS \
            -o:"$RESULT" -xsl:"$COMPILED" \
            -it:"{http://www.jenitennison.com/xslt/xspec}main" \
            || die "Error collecting test coverage data"
    else
        xslt "${saxon_custom_options_array[@]}" \
            -o:"$RESULT" -xsl:"$COMPILED" \
            -it:"{http://www.jenitennison.com/xslt/xspec}main" \
            || die "Error running the test suite"
    fi
else
    if test -n "$SCHEMATRON"; then
        # for Schematron via XQS
        if test -n "$BASEX_JAR"; then
            if test -n "$XML_CATALOG"; then
                basex -OCATALOG="$XML_CATALOG" -ODTD=true "${basex_custom_options_array[@]}" -Q"$COMPILED" > "$RESULT" \
                    || die "Error running the test suite"
            else
                basex "${basex_custom_options_array[@]}" -Q"$COMPILED" > "$RESULT" \
                    || die "Error running the test suite"
            fi
        else
            die "Executing test for Schematron with XQS requires BASEX_JAR to be defined"
        fi
    else
        if test -n "$XPROC"; then
            # For XProc
            xslt-with-pipeline "${saxon_custom_options_array[@]}" \
                -o:"$RESULT" -xsl:"$COMPILED" \
                -it:"{http://www.jenitennison.com/xslt/xspec}main" \
                || die "Error running the test suite"
        else
            # for XQuery
            if [ "${XQUERY_PROCESSOR}" = "basex" ]; then
                # XQuery with BaseX processor
                if test -n "$XML_CATALOG"; then
                    basex -OCATALOG="$XML_CATALOG" -ODTD=true "${basex_custom_options_array[@]}" -Q"$COMPILED" > "$RESULT" \
                        || die "Error running the test suite"
                else
                    basex "${basex_custom_options_array[@]}" -Q"$COMPILED" > "$RESULT" \
                        || die "Error running the test suite"
                fi
            else
                # XQuery with Saxon processor
                xquery "${saxon_custom_options_array[@]}" \
                    -o:"$RESULT" -q:"$COMPILED" \
                    || die "Error running the test suite"
            fi
        fi
    fi
fi

##
## format the report #########################################################
##

if [ -z "${HTML_REPORTER_XSL}" ]; then
    HTML_REPORTER_XSL="${XSPEC_HOME}/src/reporter/format-xspec-report.xsl"
fi
if [ -z "${COVERAGE_REPORTER_XSL}" ]; then
    COVERAGE_REPORTER_XSL="$XSPEC_HOME/src/reporter/coverage-report.xsl"
fi
if test -n "$XSPEC_HTML_REPORT_THEME"; then
    REPORT_THEME="$XSPEC_HTML_REPORT_THEME"
else
    REPORT_THEME="default"
fi

echo
echo "Formatting Report..."
xslt -o:"$HTML" \
    -s:"$RESULT" \
    -xsl:"${HTML_REPORTER_XSL}" \
    inline-css=true \
    report-theme="$REPORT_THEME" \
    || die "Error formatting the report"
if test -n "$COVERAGE"; then
    echo
    echo "Formatting Coverage Report..."
    xslt -config:"${XSPEC_HOME}/src/reporter/coverage-report-config.xml" \
        -o:"$COVERAGE_HTML" \
        -s:"$COVERAGE_XML" \
        -xsl:"${COVERAGE_REPORTER_XSL}" \
        inline-css=true \
        report-theme="$REPORT_THEME" \
        || die "Error formatting the coverage report"
    echo "Report available at $COVERAGE_HTML"
    #$OPEN "$COVERAGE_HTML"
elif test -n "$JUNIT"; then
    echo
    echo "Generating JUnit Report..."
    xslt -o:"$JUNIT_RESULT" \
        -s:"$RESULT" \
        -xsl:"$XSPEC_HOME/src/reporter/junit-report.xsl" \
        || die "Error formatting the JUnit report"
    echo "Report available at $JUNIT_RESULT"
else
    echo "Report available at $HTML"
    #$OPEN "$HTML"
fi

##
## error on test failure #####################################################
##

if [ -n "${ERROR_ON_TEST_FAILURE}" ]; then
    xslt \
        -s:"${RESULT}" \
        -xsl:"${XSPEC_HOME}/src/cli/terminate-on-test-failure.xsl" 2> /dev/null \
        || die "Found a test failure"
fi

echo "Done."
