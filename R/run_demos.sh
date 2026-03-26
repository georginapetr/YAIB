#!/bin/bash
set -e

# Run base cohort for mimic_demo and eicu_demo
echo "Running base_cohort.R for mimic_demo..."
Rscript base_cohort.R --src mimic_demo

echo "Running base_cohort.R for eicu_demo..."
Rscript base_cohort.R --src eicu_demo

# List of tasks
TASKS=("mortality.R" "aki.R" "sepsis.R" "kidney_function.R" "los.R")

for task in "${TASKS[@]}"; do
    echo "Running $task for mimic_demo..."
    Rscript "$task" --src mimic_demo

    echo "Running $task for eicu_demo..."
    Rscript "$task" --src eicu_demo
done

echo "All demos finished."
