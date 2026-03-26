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

static_vars <- c("age", "sex", "ethnic", "adm", "los_icu", "los_hosp")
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
print('Step 2 starts here!') # Debugging
message("\n--- Step 2: Applying exclusions ---")

# MANUAL TIME CAP (Replacing stop_obs_at)
message("Capping observation time at 168h...")
patients[end > as.difftime(max_len_hours, units = "hours"),
         end := as.difftime(max_len_hours, units = "hours")]

setattr(patients, "class", c("win_tbl", "ts_tbl", "id_tbl", "data.table", "data.frame"))
setattr(patients, "id_vars", ID_NAME)
setattr(patients, "index_var", "start")
setattr(patients, "dur_var", "end")
setattr(patients, "interval", hours(freq))

message("Loading exclusions (Age, LoS)...")

# FIX: Changed load_step to load_concepts to avoid cncpt_env error
x_los <- load_concepts("los_icu", src = src)
x_los[[id_vars(x_los)]] <- as.character(x_los[[id_vars(x_los)]])
excl2 <- x_los[los_icu < (6/24)]

x_age <- load_concepts("age", src = src)
x_age[[id_vars(x_age)]] <- as.character(x_age[[id_vars(x_age)]])
excl5 <- x_age[age < 18]

message("Finalizing cohort...")
excl_list <- list(excl2 = excl2, excl5 = excl5)
patients <- exclude(patients, excl_list)

attrition <- as.data.table(patients[c("incl_n", "excl_n_total", "excl_n")])
patients_final <- patients[['incl']]
print('Step 2 ends here!') # Debugging

# --- STEP 3: DATA EXTRACTION & FORMATTING ---
print('Step 3 starts here!') # Debugging
message("\n--- Step 3: Extracting and Formatting Dynamic Data ---")

# FIX: Changed load_step to load_concepts to avoid cncpt_env error
dyn <- load_concepts(dynamic_vars, src = src, interval = hours(freq))
dyn[[id_vars(dyn)]] <- as.character(dyn[[id_vars(dyn)]])

# Create the time grid for the final cohort
map_to_grid <- function(x) {
  grid <- ricu::expand(patients_final)
  merge(grid, x, all.x = TRUE)
}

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
fwrite(attrition, file.path(out_path, "attrition.csv"))

message("\nSuccess! Files saved to: ", out_path)
print('Step 4 ends here!') # Debugging