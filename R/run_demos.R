
source(".load_ricu.R")
library(yaml)

# Ensure data directory exists
if (!dir.exists("../ricu_data")) {
  dir.create("../ricu_data")
}

# Helper function to run a task
run_task <- function(script, src) {
  cmd <- sprintf("Rscript %s --src %s", script, src)
  message(paste("\n--------------------------------------------------------"))
  message(paste("Running:", cmd))
  message(paste("--------------------------------------------------------\n"))

  exit_code <- system(cmd)
  if (exit_code != 0) {
    stop(paste("Command failed with exit code", exit_code))
  }
}

# Run base cohort first (required)
run_task("base_cohort.R", "mimic_demo")
run_task("base_cohort.R", "eicu_demo")

# Run sepsis task
run_task("sepsis.R", "mimic_demo")
run_task("sepsis.R", "eicu_demo")

# Run mortality task
run_task("mortality.R", "mimic_demo")
run_task("mortality.R", "eicu_demo")

# Run AKI task
run_task("aki.R", "mimic_demo")
run_task("aki.R", "eicu_demo")

# Run Kidney Function task
run_task("kidney_function.R", "mimic_demo")
run_task("kidney_function.R", "eicu_demo")

# Run LoS task
run_task("los.R", "mimic_demo")
run_task("los.R", "eicu_demo")

message("\nAll demos completed successfully.")
