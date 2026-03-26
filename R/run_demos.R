
source(".load_ricu.R")
library(yaml)

# Ensure ricu datasets are available
# Since the user asked to run demos, we assume mimic_demo and eicu_demo are the targets.
# ricu's demos are usually downloaded on demand if not present, but let's check.

# We will run base_cohort.R and then sepsis.R for mimic_demo as a starting point,
# as the user was editing sepsis.R and asking to run demos.

run_task <- function(script, src) {
  cmd <- sprintf("Rscript %s --src %s", script, src)
  print(paste("Running:", cmd))
  system(cmd)
}

# Run base cohort first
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
