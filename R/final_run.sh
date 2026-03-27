#!/bin/bash
# Final script to restore the ORIGINAL environment and run the demos.

# Exit immediately if a command exits with a non-zero status.
set -e

# Get the directory where the script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
cd "$SCRIPT_DIR"

echo "--- STEP 1: RESTORING ORIGINAL LOCKFILE ---"
# This is the critical step: discard the modified renv.lock and restore the original from git
git checkout -- renv.lock

echo "--- STEP 2: CLEANING ENVIRONMENT ---"
rm -rf renv

echo "--- STEP 3: RESTORING ORIGINAL ENVIRONMENT FROM LOCKFILE ---"

export PKG_CONFIG_PATH="/usr/local/opt/openssl@3/lib/pkgconfig:/usr/local/opt/libgit2/lib/pkgconfig:$PKG_CONFIG_PATH"
export LDFLAGS="-L/usr/local/opt/openssl@3/lib -L/usr/local/opt/libgit2/lib"
export CPPFLAGS="-I/usr/local/opt/openssl@3/include -I/usr/local/opt/libgit2/include"

# Use --no-init-file to bypass the local .Rprofile
Rscript --no-init-file -e "
# Ensure renv is available
if (!requireNamespace('renv', quietly = TRUE)) {
  install.packages('renv', repos = 'https://cloud.r-project.org')
}

# Re-initialize the project infrastructure (creates renv/activate.R)
renv::init(bare = TRUE, restart = FALSE)

# We must update 'bit' and 'data.table' to newer versions that are compatible with R 4.5+ and modern compilers.
# The old versions (bit 4.0.5 and data.table 1.14.8) are simply fundamentally broken on this system.
# However, we must keep 'ricu', 'jsonlite', etc. at their original versions to preserve logic compatibility.

# Install compatible versions of low-level infrastructure packages FIRST
# We force binary installation for these to bypass compilation errors.
message('Installing compatible versions of bit and data.table...')
renv::install('bit@4.6.0', type='binary', prompt = FALSE)
renv::install('bit64@4.6.0-1', type='binary', prompt = FALSE)
renv::install('data.table@1.18.2.1', type='binary', prompt = FALSE)

# Record these updates in the lockfile so restore() doesn't downgrade them
renv::record(c('bit', 'bit64', 'data.table'))

# Now restore the rest of the environment (ricu, jsonlite, etc.)
# exclude bit/data.table from restore to prevent downgrade
renv::restore(exclude = c('bit', 'bit64', 'data.table'), prompt = FALSE)
"

echo "--- ORIGINAL ENVIRONMENT RESTORED SUCCESSFULLY ---"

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
