#########
TFCE
#########

If we wish to apply hypothesis tests and make statistical inferences based on frequentist p-value thresholds in neuroimaging research, then the p-values should be adjusted for multiple testing in a way that considers the spatial dependency of the tests. One popular and robust method for doing this is threshold-free cluster enhancement (TFCE), which is most commonly implemented in FSL’s randomise tool with the --T option for 3D volume data, or --T2 option for 2D or pseudo-2D data (including TBSS white matter skeletons).
In this tutorial, our neuroimaging dataset is a TBSS white matter skeleton, where the value in each voxel represents fractional anisotropy (FA). We will apply a generalised linear model to each voxel in the data, and correct the p-values with threshold-free cluster enhancement (TFCE). The sample R script accompanying this tutorial is available at https://github.com/aaron-barron/skiftiTools-Tutorials/TFCE.R. This tutorial therefore essentially replicates the functionality of FSL’s randomise --T2, and we have verified that both approaches produce identical results. Note: almost none of the code needs to be modified for the script to work out of the box, and the few places that should be modified are typically file paths and variable names for your own data, which are indicated with comments in the script.
The workflow below uses the permuco4brain R package, an add-on to the permuco package developed by Jaromil Frossard for estimating TFCE-corrected hypothesis tests with EEG data. Jaromil was very helpful with suggestions on how to adapt permuco4brain to MRI data, as we have done here. While permuco can be installed from CRAN, permuco4brain must be installed from GitHub (https://github.com/jaromilfrossard/permuco4brain/). To install permuco4brain with its full documentation, run the following two lines:
library("devtools")
install_github("jaromilfrossard/permuco4brain", build_vignettes = TRUE)

The actual statistical test with TFCE correction of p-values is very simple, using the brainperm() function from permuco4brain. However, the function requires three objects as its input, and most of this tutorial describes the creation of these three objects. Of course, if you already have any or all of these files ready to go, then you can simply read these into your R session and skip those segments of the tutorial/script. Although it may take you some time to create these objects the first time round, they can be reused over and over in future analyses, ultimately saving you time both within a project and between projects. The required objects are:
1.	design: A dataframe of covariates used in the statistical test
2.	mri: The MRI data as a 3D array
3.	graph: An adjacency matrix of the voxels
Each of these objects is explained in detail in their respective sections. Our statistical model will then take the form of model <- brainperm(mri ~ variables, data = design, graph = graph).
Start by loading all the libraries we will need.
library(tidyverse) 
library(skiftiTools) 
library(data.table) #to speed up creation of adjacency matrix
library("igraph") #to create the adjacency matrix
library("permuco") #to perform permutation tests
library("permuco4brain") #add-on to permuco for brain data
library("future") #for parallel processing (recommended)

Create input object 1: design.
This is the easiest and most straightforward object to create, and is just a dataframe of participants (rows) x variables (columns) used in your study design. You will most likely have this elsewhere on your computer or create it according to your own project. In my example, there are 112 participants and 4 variables - ID, biomarker, sex, and age. So, my dataframe will be 112 rows x 4 columns. It is entirely fine if you have superfluous columns in your dataset, they will not affect the analysis, and it does not matter how they are named or arranged, so long as they are machine-readable. It also doesn’t matter in what order the participants are arranged, or whether they all have neuroimaging data, because this will be addressed automatically in the following step. The most important thing is that the file contains a subject ID column to match it to the MRI data.
design <- read.table("data/design_matrix_example.txt", header = F)
 
Create input object 2: mri.
This is your neuroimaging data, in the form of a 3D array. Begin by reading in your tabular (skifti) neuroimaging data, which is in the form of participants (rows) x voxels (columns), using either skiftiTools::readSkifti or data.table::fread as outlined at the beginning of tutorial 1.
skifti <- readSkifti("FA_Skiftidata.txt") #modify filepath for your own data
mri_tabular <- skifti$data
mri_tabular <- data.frame(ID = rownames(mri_tabular), mri_tabular, row.names = NULL)

A quite common scenario is to have a sample size mismatch in design and mri, and this should be resolved before running our model. So, let's filter both datasets to only include common observations, and then arrange them by subject ID.
design <- design %>% filter(ID %in% mri_tabular$ID)
mri_tabular <- mri_tabular %>% filter(ID %in% design$ID)
design <- design %>% arrange(ID)
mri_tabular <- mri_tabular %>% arrange(ID)

We no longer need the ID column, so remove it.
design <- design %>% select(-ID)
mri_tabular <- mri_tabular %>% select(-ID)

Finally, we need to convert this 2D dataframe into a 3D array with the following dimensions:
•	x (rows): participants
•	y (columns): time
•	z: space
Run the code below to convert the mri dataframe into a matrix, and then into a 3D array.
mri_matrix <- as.matrix(mri_tabular)
mri <- array(mri_matrix, dim = c(nrow(mri_matrix), 1, ncol(mri_matrix)))
dimnames(mri) <- list(rownames(mri_matrix), NULL, colnames(mri_matrix))

Technical note 1: This seemingly arbitrary data transformation step from 2D matrix to 3D array is just to make the data compatible with permuco4brain::brainperm(), which was originally developed for EEG data where the time dimension is an important component. In structural or diffusion-weighted imaging, we technically only have one timepoint, so we will only have one column. The space dimension, or z-stack, was used for each electrode in the original EEG use-case; for MRI, this corresponds to voxels, so the z-dimension will have a length equal to the number of voxels in your original neuroimaging data - in this example, using the ENIGMA TBSS white matter skeleton, there will be 117,139 voxels. 
For quality control and peace of mind, check the x, y, and z dimensions of your data. This will print three numbers which should be, respectively, your number of participants, timepoints (1), and number of voxels.
dim(mri) 
Lastly, now that our mri array is correctly made, we should remove intermediate objects from the environment to save memory.
rm(mri_tabular)
rm(mri_matrix)

Create input object 3: graph.
In graph theory, an adjacency matrix is a square matrix indicating whether or not the points on a graph are adjacent/connected, whereby 0 = not connected, and 1 = connected. In our case, we will use an adjacency matrix to define the spatial relationship between the voxels in our data. This is necessary, because TFCE is based entirely on the principle of spatial contiguity: the t-statistic in a voxel is adjusted based on the values in its neighbouring voxels, so we need to give the model some instructions indicating which voxels are neighbours and which are not.
Note that this only ever needs to be done once for each brain mask/template, and in all future analyses, this step can then be skipped. In fact, we have provided you with two adjacency matrices, one for the ENIGMA DTI white matter skeleton, and one for the FMRIB58 white matter skeleton, two commonly used templates in TBSS analysis. These are available at https://github.com/aaron-barron/skiftiTools-Tutorials/data/.  So, if your data uses either of these templates, just download and unzip it; in this case, or if you have already created your adjacency matrix according to the instructions below, just run the following line of code to read your file, and then skip the rest of this section and proceed to running the statistical model.
graph <- read_rds("adjacency_matrix.rds") #modify filepath and name 
If, however, you are using a different template, such as a study-specific template or some other type of neuroimaging data, and this is your first time doing the analysis, then you will need to make an adjacency matrix. 
Technical note 2: these instructions are specifically for 2D or pseudo-2D MRI data, e.g., cortical surfaces and TBSS skeletons. The way these data differ from conventional 3D brain volumes is that neighbours are defined across only two dimensions (for cortical surface data, the cortex has been inflated into a 2D grid; a TBSS skeleton, on the other hand, is mostly one voxel thick, so can be folded into a 2D grid). If you are using some other modality which involves true 3D volume data, please continue to tutorial 7: Using non-TBSS data.
Our starting point is a text file of voxel coordinates. This text file will have been made when creating the skifti data, by including the flag --writemaskcoordinates Yes if using the skiftiTools Docker container, or by including the argument write_coordinates=TRUE if using the R function Nifti2Skifti. Although we explain each step here, really once you modify the filepath to your voxel coordinates, you can just copy and run all the code in this section to make your adjacency matrix without modifying anything else.
Let’s load that file, add an extra column that specifies the voxel names to match the names of the z slices in the mri array, and then rename the columns.
voxel_coordinates <- fread("mask_coordinates.txt”) #modify filepath for your own data
voxel_coordinates <- voxel_coordinates %>% mutate(voxel = dimnames(mri)[[3]]) %>% select(voxel, everything())
colnames(voxel_coordinates) <- c("voxel", "x", "y", "z")

Next, we encode the voxel neighbour information, and use this to build a graph where vertices are defined as voxel names and edges are connections between voxels. To make this easier, we have written a function for you called adjacency_matrix_function.R. Simply call the function, which will convert your voxel_coordinates object into the adjacency matrix. This will take a few minutes and scales in proportion to the number of voxels in your data - for reference, it takes about 3 minutes for the ENIGMA DTI white matter skeleton. So, go make a cup of tea and take a little break.
source("adjacency_matrix_function.R")
graph <- adjacency_matrix(voxel_coordinates)

Finally, write the adjacency matrix to your computer so next time you can just read it in and skip all this.
write_rds(graph, "data/adjacency_matrix.rds")

Technical note 3: We have written the function, adjacency_matrix.R to make this section easier. Users who are proficient in R or who are interested in what’s going are invited to look through the code or write their own code if they prefer an alternative approach. For each voxel, there are 26 possible faces, edges, or corners at which other voxels can neighbour it. Search these locations for neighbouring voxels, and each time one is found, append it to a list of all voxel-voxel connections called edges_list. This will take a few minutes. By reading the voxel_coordinates file with fread from the package data.table, the object was created as a data.table instead of a data.frame. This offers massive speed up, reducing the operation from several hours to a few minutes. This is also the purpose of the setDT and setkey functions, which facilitate faster merging of the neighbour information to the data.table within the for-loop.).
neighbour_offsets <- expand.grid(x = -1:1, y = -1:1, z = -1:1) %>% 
  filter(x != 0 | y != 0 | z != 0)

setDT(voxel_coordinates)
setkey(voxel_coordinates, x, y, z)
edges_list <- list()

for(i in seq_len(nrow(voxel_coordinates))) {
  
  neighbour_coordinates <- data.frame(
    x = voxel_coordinates$x[i] + neighbour_offsets$x,
    y = voxel_coordinates$y[i] + neighbour_offsets$y,
    z = voxel_coordinates$z[i] + neighbour_offsets$z)
  
  neighbours <- voxel_coordinates[neighbour_coordinates, nomatch = 0L]
  
  if (nrow(neighbours) > 0) {edges_list[[i]] <- cbind(voxel_coordinates$voxel[i],neighbours$voxel)}
}

This loop creates edges_list, a list of all voxel-voxel connections. We then convert edges_list into a matrix by row, sort by first voxel name, and remove duplicate neighbour edges.

edge_matrix <- do.call(rbind, edges_list)
edge_matrix <- unique(apply(edge_matrix, MARGIN = 1, sort))

The resulting edge_matrix is a wide matrix where each column is an edge, named V1 to Vn, so that every column represents one unique voxel-to-voxel connection. There are two rows, which give the names of the two neighbouring voxels that define that edge.
 
Now we are ready to create the adjacency matrix, using the function make_empty_graph from the R package igraph. We define the vertices as the voxel names, and the edges as the neighbour information.
graph <- make_empty_graph(n = 0, directed = FALSE) + vertices(voxel_coordinates$voxel) + edges(edge_matrix)

Run your permutation test.
We can now run the permutation test with the brainperm() function, using standard R model syntax (y ~ x). Even if we do not parallelise this code, brainperm() by default includes multiprocessing with the future package, which limits the size of variables that can be passed to worker processes at 500 MB. To remove this limit, which would otherwise be prohibitive, run:
options(future.globals.maxSize = Inf)
In the code below, a generalised linear model is first fit to every voxel in your data, then multiple permutations are performed to estimate the TFCE-statistic, and lastly the distribution of TFCE statistics across all permutations is used to calculate the TFCE-adjusted p-value in each voxel. The only thing that you should necessarily need to change in the code below is the names of the x variables in the model to match those in your own data. Nevertheless, please read the notes below before running this for the first time.
start_time <- Sys.time()
model <- brainperm(mri ~ biomarker + sex + age, #modify with your own variable names
                   data = design, graph = graph, test = "t", multcomp = "tfce", E = 1, H = 2, ndh = 100,
                   effect = 2, 
                   np = 5000) 
end_time <- Sys.time()
print(paste("Time taken for 5000 permutations =", end_time-start_time))
Some noteworthy points on setting up your model:
•	The argument data defines your design matrix name; the argument graph defines the adjacency matrix name.
•	The formula mri ~ x1 + x2 + x3 tests each of the three x variables. The formula mri ~ x1*x2*x3 tests each of the three x variables, but also pairwise interactions.
•	By default, brainperm will estimate t-statistics and p-values for all terms in your model sequentially, which can be extremely time-consuming if you do not want them all. The effect argument restricts the estimation of statistics to a user-defined x variable(s). The indexing begins with 1 for the intercept, and then 2 to n for your covariates in the order that you list them in the model. So, keeping effect = 2 will only estimate statistics for the first covariate in the model, in our example biomarker, while holding all others constant.
•	Keep test = "t" to estimate two-tailed t-statistics. The default is test = "Fisher", which would estimate F-statistics for an ANOVA main effect.
•	Keep multcomp = "tfce" to adjust p-values by TFCE. It is worth adding that the traditional, and computationally less demanding, cluster-mass method is also available (multcomp = "clustermass"), but this tutorial focuses only on TFCE.
•	E and H provide the weight for cluster width and height, respectively. These should be kept at E = 1 and H = 2 when using TBSS skeleton or cortical surface data. If using 3D volume data, please continue to tutorial 7: Using non-TBSS data.
•	ndh specifies the number of cluster-forming thresholds tested during TFCE. The default is 500, but setting it to ndh = 100 will save a lot of memory and is recommended. The user may alternatively specify a lower value, but the TFCE values will become increasingly imprecise as ndh decreases.
•	np specifies the number of permutations. Keep np = 5000 to run 5000 permutations (which is the default). This takes a long time, so for testing purposes, we recommend you first run the model with np = 10, which will take a few minutes to execute, and ensure the code works and gives you valid (although inaccurate) results. When you are happy with this, overwrite these objects with a model performing 5000 permutations.
•	Lastly, this is computationally non-trivial, and we strongly recommend running this in parallel on a computer or high performance computing environment with multiple cores and lots of memory. For full details, read the computational requirements section at the end of this tutorial.

Results
Once the model has finished running, save the results to your computer, extract the statistics into a dataframe, and delete objects to save memory.
write_rds(model, "model_results.rds")

tfce_results <- data.frame(cbind(
  voxel = dimnames(mri)[[3]],
  tstat = as.vector(model$multiple_comparison$age$uncorrected$statistic), #modify "biomarker" to match your own variable name
  tfce = as.vector(model$multiple_comparison$age$tfce$data$tfce), #modify "biomarker" to match your own variable name
  corrected_p_positive = as.vector(model$multiple_comparison_greater$age$tfce$data$pvalue), #modify "biomarker" to match your own variable name
  corrected_p_negative = as.vector(model$multiple_comparison_less$age$tfce$data$pvalue))) #modify "biomarker" to match your own variable name

rm(mri)
rm(design)
rm(graph)
rm(model)

We can now plot the distribution of statistics or project them back onto the brain as we outlined in tutorial 1. In fact, let’s replicate the volcano and density plots from tutorial 1, by joining our new TFCE-corrected results to our old t-test and linear model results dataframes.
First, let’s make a volcano plot for FA ~ sex (male vs female). Read the t-test results from tutorial 1, and join them to the TFCE-corrected p-value results from having run brainperm(mri ~ sex).
plot_data <- read.csv("ttest.csv") %>% left_join(., tfce_results, by = "voxel")
Now, run the volcano plot code from tutorial 1, except that instead of -log10(p-value) on the y-axis, we will plot -log10(TFCE-corrected p-value). The result looks a bit strange, only because the TFCE-corrected p-value of a voxel bears no obvious relation to its nominal (unadjusted) p-value, and this kind of plot is rarely reported in neuroimaging studies. Nevertheless, the plot is quite interesting, and shows how many voxels have higher FA in males, and how many in females, with a TFCE-corrected p < 0.05.
plot_data %>% 
  mutate(effect = case_when(corrected_p_positive < 0.05  & log2fc > 0 ~ "Increase", corrected_p_positive < 0.05  & log2fc < 0 ~ "Decrease", TRUE ~ "Spurious")) %>% 
  ggplot(., aes(x = log2fc, y = -log10(corrected_p_positive), colour = effect, size = effect)) + 
  geom_point(alpha = 0.65) +
  labs(x = expression(log[2]("Fold change")), y = expression(-log[10]("TFCE-corrected p-value"))) +
  geom_hline(yintercept = -log10(0.05), linetype="dashed", colour = "black", alpha = 0.5, size = 0.5) +
  annotate("text", label = "p < 0.05", x=0, y=-log10(0.025), size = 3, alpha = 0.5) +
  scale_colour_manual(values = c("#57A3D6", "#c4193b", "grey")) +
  scale_size_manual(values = c(1, 1, 0.1), guide = "none") +
  theme(plot.background = element_blank(), panel.background = element_blank(), legend.position = "none")

#Save
ggsave("volcano_plot_tfce.png", units = "px", width = 1500, height = 1500) #modify dimensions if you want; modify filepath if working directory differs from output directory
 
Now, let’s do the same thing with our linear model results, and construct a density plot to show the distribution of nominal and TFCE-corrected values. Read the linear model results from tutorial 1, and join them to TFCE-corrected p-value results from having run brainperm(mri ~ age + sex).
plot_data <- read.csv("linear_model.csv") %>% left_join(., tfce_results, by = "voxel") %>% 
  pivot_longer(cols = c(pval, corrected_p_positive), names_to = "model")
And then build the plot. You can see that the distribution of nominal and TFCE-corrected p-values do not resemble each other.
plot_data %>% 
  ggplot(., aes(x=value, fill = model, colour = model)) +
  geom_density(alpha = 0.3, linewidth = 1.5) +
  scale_fill_manual(values = c("#FE9A37", "#7C86FF"), labels = c("TFCE-corrected", "Nominal")) +
  scale_colour_manual(values = c("#FE9A37", "#7C86FF"), labels = c("TFCE-corrected", "Nominal")) +
  labs(x = "p-value", y = "Density") +
  xlim(-0.05, NA) +
  theme(panel.background = element_blank(), plot.background = element_blank(),
        legend.position = c(0.65, 0.8), legend.title = element_blank(), legend.background = element_blank())

#Save
ggsave("density_plot_tfce.png", units = "px", width = 1500, height = 1500) #modify dimensions if you want; modify filepath if working directory differs from output directory
 
But normally in this case, you will want to see the distribution of TFCE-corrected p-values in the brain, and if any pass a statistical significance threshold, to see where they are. As such, the last step is for us to transform our results back into NIfTI files and save these onto our computer, just as we did at the end of tutorial 1. One noteworthy point is that the most common way to show these results is not as p-values, but as one-minus-p-values, so that increasing colour intensity denotes a decreasing probability of observing these results by chance alone. So, we will create a one-minus-p-value results column before converting to skifti and then to NIfTI.
tfce_results <- tfce_results %>% 
  mutate(one_minus_p_positive = 1 - corrected_p_positive) %>% 
  mutate(one_minus_p_negative = 1 - corrected_p_negative) %>% 
  select(tstat, tfce, one_minus_p_positive, one_minus_p_negative)

tabular_results <- as.matrix(t(tfce_results))
skifti_results <- c(skifti[names(skifti) != "data"], list(data = tabular_results)) 
skifti_results$refdata <- "DTI_FA_skeleton_mask.nii.gz" #modify filepath to your mask
nifti_results <- Skifti2Nifti(skifti_results)

library(RNifti)

writeNifti(nifti_results[[1]], "tstat.nii.gz") #modify the index number and output filename appropriately
writeNifti(nifti_results[[2]], "tfce.nii.gz") #modify the index number and output filename appropriately
writeNifti(nifti_results[[3]], "one_minus_pval_positive.nii.gz") #modify the index number and output filename appropriately
writeNifti(nifti_results[[4]], "one_minus_pval_negative.nii.gz") #modify the index number and output filename appropriately

 
Example of voxel-wise TFCE-corrected p-values in the TBSS skeleton. Blue voxels are those with corrected p < 0.05 for a negative contrast (those voxels with a value above 0.95 in the NIfTI file we saved, called one_minus_pval_negative.nii.gz).


Computational requirements:
•	Most commands in this tutorial run in a matter of a few seconds and require very little computational resources. The permutation testing with brainperm, however, is computationally non-trivial, although the exact run-time and memory requirements will depend on your number of subjects, voxels, covariates in the model, and CPU cores available to you on your computer. We strongly recommend parallelisation of brainperm, but if you only have a single CPU core, the model will still run with a few GB of memory, although it will take an extremely long time, for example one day, and very likely slow down your computer as it runs - in that case we recommend setting the model to run at the end of your workday and coming back for your results the following day. 
•	If, however, you have multiple CPU cores and a lot of memory at your disposal, then brainperm implements easy parallelisation with the futures package. All you need to do, before running brainperm, is to run plan(multisession, workers = n), where n is the number of cores over which to distribute the work. This launches n socket processes, one on each core. Importantly, as n increases, the computational speed-up increases, but so does the memory requirement, as each socket keeps a large copy of the data in memory. For example, setting workers = 6 can speed up the run-time from almost 24 hours to just over two, but can increase the memory requirement from 5 GB to 30 GB. This is not a problem on a high-performance computing environment where you can use tens or potentially even hundreds of GB of RAM to achieve massive speed-up, but on a computer with 32 or 64 GB RAM, it’s possible that parallelising over more cores is not necessarily better - for example, if you have eight cores, then using all eight may reach your computer’s memory limit, and in that case it may be better to only use five or six. In any case, once you arrive at an optimal or acceptable number of cores, your model should run in a few hours.
