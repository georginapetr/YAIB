#!/bin/bash
# This script restores the original project environment and runs the demos.
# It will take a long time as it compiles old packages from source.

# Exit immediately if a command exits with a non-zero status.
set -e

# Get the directory where the script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
cd "$SCRIPT_DIR"

echo "--- STEP 1: RESTORING ORIGINAL LOCKFILE ---"
git checkout -- renv.lock

echo "--- STEP 2: CLEANING OLD ENVIRONMENT ---"
rm -rf renv

echo "--- STEP 3: RESTORING ORIGINAL ENVIRONMENT (WILL TAKE A LONG TIME) ---"

# Set environment variables to help R find the Homebrew libraries for compilation
export PKG_CONFIG_PATH="/usr/local/opt/openssl@3/lib/pkgconfig:/usr/local/opt/libgit2/lib/pkgconfig:/usr/local/opt/udunits/lib/pkgconfig:$PKG_CONFIG_PATH"
export LDFLAGS="-L/usr/local/opt/openssl@3/lib -L/usr/local/opt/libgit2/lib -L/usr/local/opt/udunits/lib"
export CPPFLAGS="-I/usr/local/opt/openssl@3/include -I/usr/local/opt/libgit2/include -I/usr/local/opt/udunits/include"

# Use --no-init-file to bypass the local .Rprofile during the setup
Rscript --no-init-file -e "
# Ensure renv is available
if (!requireNamespace('renv', quietly = TRUE)) {
  install.packages('renv', repos = 'https://cloud.r-project.org')
}

# Re-initialize the project infrastructure (creates renv/activate.R)
renv::init(bare = TRUE, restart = FALSE)

# Restore all packages from the original lockfile.
# This will compile many packages from source.
renv::restore(prompt = FALSE)
"

echo "--- ORIGINAL ENVIRONMENT RESTORED SUCCESSFULLY ---"

# Function to run R scripts
run_r_script() {
  script_name=$1
  shift
  echo "Running $script_name $@"
  Rscript "$script_name" "$@"
}

echo "--- STEP 4: RUNNING DEMOS ---"

# Run base cohort first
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
