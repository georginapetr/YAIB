#!/bin/bash
# Script to rebuild the R environment from scratch and run the demos.

# Exit immediately if a command exits with a non-zero status.
set -e

# Get the directory where the script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
cd "$SCRIPT_DIR"

# We only clean if the lockfile is from the OLD incompatible version (has 4.2.2)
if grep -q "4.2.2" renv.lock 2>/dev/null; then
  echo "--- STEP 1: CLEANING OLD ENVIRONMENT ---"
  rm -f renv.lock
  rm -rf renv
fi

echo "--- STEP 2: BUILDING/UPDATING ENVIRONMENT ---"

export PKG_CONFIG_PATH="/usr/local/opt/openssl@3/lib/pkgconfig:/usr/local/opt/libgit2/lib/pkgconfig:$PKG_CONFIG_PATH"
export LDFLAGS="-L/usr/local/opt/openssl@3/lib -L/usr/local/opt/libgit2/lib"
export CPPFLAGS="-I/usr/local/opt/openssl@3/include -I/usr/local/opt/libgit2/include"

# First, ensure renv is installed and the project is initialized.
# We use --no-init-file to avoid errors if renv/activate.R is missing.
Rscript --no-init-file -e "
if (!requireNamespace('renv', quietly = TRUE)) {
  install.packages('renv', repos = 'https://cloud.r-project.org')
}
if (!file.exists('renv.lock')) {
  renv::init(bare = TRUE, restart = FALSE)
}
"

# Now, run the installation within the renv-activated environment.
# We do NOT use --no-init-file here, so that .Rprofile runs and activates the project library.
Rscript -e "
# List of essential packages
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
  'jsonlite',
  'lubridate'
)

# Install packages into the project library
renv::install(packages_to_install, type = 'binary', prompt = FALSE)
renv::snapshot()
"

echo "--- ENVIRONMENT READY ---"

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
