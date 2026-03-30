library(ricu)
library(argparser)
library(assertthat)
library(rlang)
library(data.table)
library(vctrs)
library(yaml)
library(lubridate)

source(".load_ricu.R")
source("src/misc.R")
source("src/steps.R")
source("src/sequential.R")
source("src/obs_time.R")

p <- arg_parser("Extract and preprocess ICU mortality data")
p <- add_argument(p, "--src", help="source database", default="mimic_demo")
argv <- parse_args(p)
src <- argv$src

conf <- yaml.load_file("../config.yaml")
path <- file.path(conf$out_dir, "base")

freq <- 1L
max_len_hours <- 7 * 24 # 168 hours

# Removed 'ethnic' because it's not in the mimic_demo dictionary
static_vars <- c("age", "sex", "adm", "los_icu", "los_hosp")
dynamic_vars <- c("alb", "alp", "alt", "ast", "be", "bicar", "bili", "bili_dir",
                  "bnd", "bun", "ca", "cai", "ck", "ckmb", "cl", "crea", "crp",
                  "dbp", "fgn", "fio2", "glu", "hgb", "hr", "inr_pt", "k", "lact",
                  "lymph", "map", "mch", "mchc", "mcv", "methb", "mg", "na", "neut",
                  "o2sat", "pco2", "ph", "phos", "plt", "po2", "ptt", "resp", "sbp",
                  "temp", "tnt", "urine", "wbc")

# --- STEP 1: INITIAL LOADING ---
print('Step 1 starts here!') # Debugging
message("\n--- Step 1: Creating cohort ---")
patients <- load_concepts("los_icu", src)
ID_NAME  <- id_vars(patients)

dt <- as.data.table(patients)
dt[, (ID_NAME) := as.character(get(ID_NAME))]
dt[, start := as.difftime(0, units = "hours")]
dt[, end   := as.difftime(as.numeric(los_icu) * 24, units = "hours")]

# FIX: Added key to resolve the NULL key issue from debug log
setkeyv(dt, ID_NAME)

patients <- dt
message("Success: Table initialized.")
print('Step 1 ends here!') # Debugging

# ==========================================================
# --- THE DEBUGGING BLOCK (STRICTLY FOR INSPECTION) ---
# ==========================================================
print('Debugging starts here!')
message("\n--- DEBUG: Metadata Inspection ---")
message("1. Object Class:")
print(class(patients))

message("\n2. Internal Attributes (The 'Master Index'):")
str(attributes(patients))

message("\n3. data.table Key:")
print(key(patients))

message("\n4. Column Types:")
print(sapply(patients, class))
message("--- End of Debugging Block ---\n")
print('Debugging ends here!')
# ==========================================================

# --- STEP 2: EXCLUSIONS (MANUAL BYPASS) ---
# --- STEP 2: EXCLUSIONS (SIMPLE VERSION FOR MACBOOK) ---
print('Step 2 starts here!')
message("\n--- Step 2: Applying exclusions ---")

# 1. Manual Time Cap (This part is working fine)
patients[end > as.difftime(max_len_hours, units = "hours"),
         end := as.difftime(max_len_hours, units = "hours")]

# 2. Get the IDs of patients who are too young or stayed too short
# We pull them into simple character lists
message("Loading exclusions (Age, LoS)...")

x_los <- load_concepts("los_icu", src = src)
excl_los_ids <- as.character(x_los[los_icu < (6/24)][[id_vars(x_los)]])

x_age <- load_concepts("age", src = src)
excl_age_ids <- as.character(x_age[age < 18][[id_vars(x_age)]])

# 3. Filter your main table (The "Bypass" that fixes your error)
# This replaces the crashing 'exclude()' function entirely
patients_final <- patients[
  !(get(ID_NAME) %in% excl_los_ids) &
  !(get(ID_NAME) %in% excl_age_ids)
]

# 4. Print the numbers for your meeting
message(paste("Initial count:", nrow(patients)))
message(paste("Final count:", nrow(patients_final)))

print('Step 2 ends here!')

# --- STEP 3: DATA EXTRACTION & FORMATTING ---
print('Step 3 starts here!') # Debugging
message("\n--- Step 3: Extracting and Formatting Dynamic Data ---")

# FIX: Changed load_step to load_concepts to avoid cncpt_env error
dyn <- load_concepts(dynamic_vars, src = src, interval = ricu::hours(freq))
dyn[[id_vars(dyn)]] <- as.character(dyn[[id_vars(dyn)]])

# Update the map_to_grid function (The "Re-Labeling" Fix)
map_to_grid <- function(x) {

  # Temporary re-labeling so ricu knows what it's looking at
  # This tells the 'expand' function: "This is an ID table and the ID is icustay_id"
  temp_patients <- copy(patients_final)
  setattr(temp_patients, "class", c("id_tbl", "data.table", "data.frame"))
  setattr(temp_patients, "id_vars", ID_NAME)

  # Now expand will work because it sees the 'id_vars'
  grid <- ricu::expand(temp_patients,
                       step_size = freq,
                       start_var = "start",
                       end_var = "end")

  # Ensure IDs are characters for the merge
  grid[[ID_NAME]] <- as.character(grid[[ID_NAME]])
  x[[id_vars(x)]] <- as.character(x[[id_vars(x)]])

  merge(grid, x, all.x = TRUE)
}
print('map_to_grid fix worked as intended!')

# FIX: Replaced function_step (which uses load_step internals) with direct mapping
dyn_fmt <- map_to_grid(dyn)
rename_cols(dyn_fmt, c(ID_NAME, "time"), meta_vars(dyn_fmt), by_ref = TRUE)


# Static data formatting
sta <- load_concepts(static_vars, src = src)
sta[[id_vars(sta)]] <- as.character(sta[[id_vars(sta)]])
sta_fmt <- sta[get(id_vars(sta)) %in% patients_final[[ID_NAME]]]
rename_cols(sta_fmt, ID_NAME, id_vars(sta), by_ref = TRUE)
print('Step 3 ends here!') # Debugging

# --- STEP 4: OUTPUT ---
print('Step 4 starts here!') # Debugging
message("\n--- Step 4: Saving Output ---")
out_path <- file.path(path, src)
if (!dir.exists(out_path)) dir.create(out_path, recursive = TRUE)

arrow::write_parquet(dyn_fmt, file.path(out_path, "dyn.parquet"))
arrow::write_parquet(sta_fmt, file.path(out_path, "sta.parquet"))
#fwrite(attrition, file.path(out_path, "attrition.csv"))

message("\nSuccess! Files saved to: ", out_path)
print('Step 4 ends here!') # Debugging