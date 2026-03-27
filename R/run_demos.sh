#!/bin/bash
# Script to run all demo tasks for mimic_demo and eicu_demo

# Exit immediately if a command exits with a non-zero status.
set -e

# Get the directory where the script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
cd "$SCRIPT_DIR"

echo "Starting demo runs from $SCRIPT_DIR..."

# Check if ricu_data directory exists, if not, create it
RICU_DATA_DIR="../ricu_data"
if [ ! -d "$RICU_DATA_DIR" ]; then
  echo "Creating directory $RICU_DATA_DIR..."
  mkdir -p "$RICU_DATA_DIR"
fi

# Function to run R scripts
run_r_script() {
  script_name=$1
  shift
  echo "Running $script_name $@"

  # Try to run the script. If it fails, print a message.
  # We use the user's R environment.
  Rscript "$script_name" "$@"
}

echo "Checking and updating dependencies..."

export PKG_CONFIG_PATH="/usr/local/opt/openssl@3/lib/pkgconfig:/usr/local/opt/libgit2/lib/pkgconfig:$PKG_CONFIG_PATH"
export LDFLAGS="-L/usr/local/opt/openssl@3/lib -L/usr/local/opt/libgit2/lib"
export CPPFLAGS="-I/usr/local/opt/openssl@3/include -I/usr/local/opt/libgit2/include"

Rscript -e "
if (!requireNamespace('renv', quietly = TRUE)) install.packages('renv', repos='https://cloud.r-project.org');
renv::init(bioconductor = FALSE, bare = TRUE, restart = FALSE);

tryCatch({
  # bit/bit64: latest versions
  message('Ensuring bit/bit64 are up to date...');
  renv::install(c('bit', 'bit64'), prompt = FALSE);
  renv::record(c('bit', 'bit64'));

  # Binary installs for heavy/problematic packages
  message('Ensuring arrow is installed as binary...');
  renv::install('arrow', type = 'binary', prompt = FALSE);
  renv::record('arrow');

  message('Ensuring data.table is installed as binary (latest version)...');
  renv::install('cran::data.table', type = 'binary', prompt = FALSE);
  renv::record('data.table');

  message('Ensuring jsonlite is installed as binary (latest version)...');
  renv::install('jsonlite', type = 'binary', prompt = FALSE);
  renv::record('jsonlite');

  message('Ensuring openssl is installed as binary (latest version)...');
  renv::install('openssl', type = 'binary', prompt = FALSE);
  renv::record('openssl');

  message('Ensuring curl is installed (source/binary check)...');
  renv::install('curl', type = 'source', prompt = FALSE);
  renv::record('curl');

  message('Ensuring units/yaml are installed...');
  renv::install(c('units', 'yaml'), prompt = FALSE);
  renv::record(c('units', 'yaml'));

  # Both 0.6.0 (monkeypatch) and 0.6.3 (CRAN) fail with the same error:
  # 'assert_that(is.list(x))' fails in load_dictionary.
  # This implies that the JSON configuration files are being read incorrectly, likely due to 'jsonlite'
  # returning a different structure than expected (e.g. simplifying vectors when it shouldn't).

  # The jsonlite version in the original lockfile was 1.8.4. We forced an update to 2.0.0.
  # This update might be simplifying single-element lists into scalars, breaking ricu's expectation.

  # We will try to downgrade jsonlite to 1.8.4 to match the lockfile behavior.
  # Since source installation of 1.8.4 failed earlier, we will try to install the BINARY for 1.8.4 specifically
  # or find a way to install it that works.
  # If binary 1.8.4 is not available for R 4.5, we might be stuck.
  # BUT, older binaries for R 4.4/4.3 might work or we can try to install source again with flags.

  message('Downgrading jsonlite to 1.8.8 (older stable) to see if it fixes list parsing...');
  # We try a slightly older version that is known to work with ricu 0.6.0
  renv::install('jsonlite@1.8.8', type='binary', prompt = FALSE);
  renv::record('jsonlite');

  message('Restoring other dependencies...');
  renv::restore(exclude = c('ricu', 'jsonlite'), prompt = FALSE)
}, error = function(e) {
  message('Dependency installation failed: ', e$message);
  quit(status = 1)
})
"

# Run base cohort first - this is a dependency for other tasks
echo "--------------------------------------------------------"
echo "Step 1: Running base_cohort.R (Required for all tasks)"
echo "--------------------------------------------------------"
run_r_script base_cohort.R --src mimic_demo
run_r_script base_cohort.R --src eicu_demo

# Run other tasks
echo "--------------------------------------------------------"
echo "Step 2: Running mortality.R"
echo "--------------------------------------------------------"
run_r_script mortality.R --src mimic_demo
run_r_script mortality.R --src eicu_demo

echo "--------------------------------------------------------"
echo "Step 3: Running sepsis.R"
echo "--------------------------------------------------------"
run_r_script sepsis.R --src mimic_demo
run_r_script sepsis.R --src eicu_demo

echo "--------------------------------------------------------"
echo "Step 4: Running aki.R"
echo "--------------------------------------------------------"
run_r_script aki.R --src mimic_demo
run_r_script aki.R --src eicu_demo

echo "--------------------------------------------------------"
echo "Step 5: Running kidney_function.R"
echo "--------------------------------------------------------"
run_r_script kidney_function.R --src mimic_demo
run_r_script kidney_function.R --src eicu_demo

echo "--------------------------------------------------------"
echo "Step 6: Running los.R"
echo "--------------------------------------------------------"
run_r_script los.R --src mimic_demo
run_r_script los.R --src eicu_demo

echo "--------------------------------------------------------"
echo "All demos completed successfully."
echo "--------------------------------------------------------"
