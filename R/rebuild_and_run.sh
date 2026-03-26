#!/bin/bash
# Script to rebuild the R environment from scratch and run the demos.

# Exit immediately if a command exits with a non-zero status.
set -e

# Get the directory where the script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
cd "$SCRIPT_DIR"

echo "--- STEP 1: CLEANING OLD ENVIRONMENT ---"
# Remove the old lockfile and library to ensure a completely fresh start
rm -f renv.lock
rm -rf renv

echo "--- STEP 2: BUILDING NEW, COMPATIBLE ENVIRONMENT ---"

# Set environment variables for any source compilations that might be needed
export PKG_CONFIG_PATH="/usr/local/opt/openssl@3/lib/pkgconfig:/usr/local/opt/libgit2/lib/pkgconfig:$PKG_CONFIG_PATH"
export LDFLAGS="-L/usr/local/opt/openssl@3/lib -L/usr/local/opt/libgit2/lib"
export CPPFLAGS="-I/usr/local/opt/openssl@3/include -I/usr/local/opt/libgit2/include"

# This R script will initialize a new environment and install the latest versions of key packages.
# We prioritize binaries to speed up the process on this machine.
Rscript -e "
# Initialize a new, bare renv environment
renv::init(bare = TRUE)

# List of essential packages for the project
packages_to_install <- c(
  'ricu',
  'argparser',
  'assertthat',
  'rlang',
  'data.table',
  'vctrs',
  'yaml',
  'arrow',
  'openssl',
  'curl',
  'units',
  'jsonlite'
)

# Install the packages, preferring binaries
# This will also install all their dependencies
renv::install(packages_to_install, type = 'binary', prompt = FALSE)

# Take a snapshot of the new, working environment
renv::snapshot()
"

echo "--- NEW ENVIRONMENT BUILT SUCCESSFULLY ---"

# Function to run R scripts
run_r_script() {
  script_name=$1
  shift
  echo "Running $script_name $@"
  Rscript "$script_name" "$@"
}

echo "--- STEP 3: RUNNING DEMOS ---"

# Run base cohort first - this is a dependency for other tasks
echo "--------------------------------------------------------"
echo "Running base_cohort.R (Required for all tasks)"
echo "--------------------------------------------------------"
run_r_script base_cohort.R --src mimic_demo
run_r_script base_cohort.R --src eicu_demo

# Run other tasks
echo "--------------------------------------------------------"
echo "Running mortality.R"
echo "--------------------------------------------------------"
run_r_script mortality.R --src mimic_demo
run_r_script mortality.R --src eicu_demo

echo "--------------------------------------------------------"
echo "Running sepsis.R"
echo "--------------------------------------------------------"
run_r_script sepsis.R --src mimic_demo
run_r_script sepsis.R --src eicu_demo

echo "--------------------------------------------------------"
echo "Running aki.R"
echo "--------------------------------------------------------"
run_r_script aki.R --src mimic_demo
run_r_script aki.R --src eicu_demo

echo "--------------------------------------------------------"
echo "Running kidney_function.R"
echo "--------------------------------------------------------"
run_r_script kidney_function.R --src mimic_demo
run_r_script kidney_function.R --src eicu_demo

echo "--------------------------------------------------------"
echo "Running los.R"
echo "--------------------------------------------------------"
run_r_script los.R --src mimic_demo
run_r_script los.R --src eicu_demo

echo "--------------------------------------------------------"
echo "All demos completed successfully."
echo "--------------------------------------------------------"
