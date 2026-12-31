##########################################################################
Linear models, t-tests, and generalised additive (non-linear) models.
###########################################################################
  
This is the most common kind of analysis applied with existing tools, whereby some statistical model (almost always a generalised linear model or t-test) is applied to each voxel in the NIfTI file. In this tutorial, we will show how to apply the same kind of tests to skifti (tabular) neuroimaging data in R. The main advantage to this approach is that it is extremely flexible, and allows users to extract additional parameters from their models, and fit entirely new types of models, typically not offered in neuroimaging analysis suites; additionally, it allows model definition with standard R model syntax, and can run on any operating system without any dependencies beyond the R packages loaded in the examples. However, this can also be challenging for users new to R, and for this reason, we offer detailed code and a sample script for beginning your analysis.
In this tutorial, our neuroimaging dataset is a TBSS white matter skeleton, where the value in each voxel represents fractional anisotropy (FA). We will apply a linear model, t-test, and generalised additive model to each voxel in the data. 

The sample R script accompanying this tutorial is available at `<https://github.com/aaron-barron/skiftiTools-Tutorials/voxelwise_statistics.R.<_

Start by loading the tidyverse and skiftTools R packages. Other packages can be loaded later for downstream steps.

.. code-block:: R

  library(tidyverse)
  library(skiftiTools)

If you already have skifti data from having run the skiftiTools Docker container or from a previous R session, then read it into this session with the readSkifti function. If, however, you only have the data as a 4D NIfTI file and need to convert it to skifti data, then use the Nifti2Skifti function, in which you need to specify the filepath from your current working directory to (1) your 4D subject-per-volume NIfTI file, and (2) the corresponding single-volume binary mask.
#A If you already have the skifti data:

.. code-block:: R

  skifti <- readSkifti("FA_Skiftidata.txt") #modify filepath for your own data

#B If you only have the data as a 4D NIfTI and need to convert it to skifti data:

.. code-block:: R

  skifti <- Nifti2Skifti(Nifti_data = "filepath_to_mri_data.nii.gz", #modify filepath for your own data
                         Nifti_skeleton = "filepath_to__mask.nii.gz", #modify filepath for your own data
                         write_coordinates = TRUE)
  writeSkifti(skifti, basename = "FA", overwrite = TRUE)

The object will be a list of either eight or nine items, depending on whether or not you specified the flag to write mask coordinates - the first seven or eight items are metadata associated with the MRI (which can be used for later file conversion back NIfTI, but are otherwise not needed for analysis), while the last item is a matrix of the actual voxel-wise values for each subject. The subject ID is stored as the row name, so this can be changed to an initial ID column for dataset matching.

.. code-block:: R

  data <- skifti$data
  data <- data.frame(ID = rownames(data), data, row.names = NULL)

Note: Users may prefer to read only the tabular dataset and ignore the metadata used for file conversion, in which case the fread function from data.table package can offer more efficient loading of very large files. The corresponding R code would be:

.. code-block:: R

  library("data.table")
  data <- fread("FA_Skiftidata.txt", header = F, skip = 8

 
In the resulting data object, each column represents the signal intensity or value in a given voxel. Thus, using the ENIGMA DTI skeleton template, for example, there will be 117,139 columns plus one additional column for subject IDs. Join this to your subject covariate data by a matching ID column. Your covariate data will be study-specific and include whatever variables you are interested in examining and controlling for in your own research. In the current example, we use only sex and age, but this dataset can contain as many demographic, clinical, psychological, physiological, or other variables as you wish.

.. code-block:: R
                
  metadata <- read.csv("study_metadata.csv") #modify filepath for your own data 
  data <- left_join(metadata, data, by = "ID")

 
You can now perform whatever statistical test in each voxel, and extract whatever parameters you like. This is not computationally demanding and will run on a standard desktop computer. However, this can take hours to run in a loop, so we recommend instead using a custom function within lapply (operating over rows instead of columns and first writing the results to a list rather than a dataframe is much more efficient in R); for further speed-up, users may optionally choose to parallelise this operation (this is not necessary, but it will get you your results sooner). We provide three examples below, with comments to explain each operation and highlight the areas users may wish to modify for their own data. These examples perform a linear model, a t-test, and a generalised additive model, respectively, where the outcome is voxel-wise FA; however, you can modify this code or write your own to perform any kind of statistical test, such as ANOVA or ANCOVA, or invert the model so that the voxel-wise brain values are independent variables and carry out logistic regression. We have included a separate tutorial to show an example of voxel-wise elastic net regression.

Example 1: Linear model for FA ~ age adjusted for sex.
=======================================================

.. code-block:: R

  #Write function
  linear_model <- function(voxel, data) {
    
    message("Voxel ", match(voxel, voxels), " of ", length(voxels))
    
    model <- lm(formula = as.formula(paste0(voxel, " ~ age + sex")), data = data) #modify with your variable names
    
    #extract statistics for the second term in the model (age; the first term is always the intercept by default)
    #modify if you want to save additional information, for example effect sizes or p-values for other terms in the model
    coef <- summary(model)$coefficients[2,1]
    error <- summary(model)$coefficients[2,2]
    tstat <- summary(model)$coefficients[2,3]
    pval <- coef(summary(model))[2, 4]
    r2 <- tstat^2 / (tstat^2 + df.residual(model))
  
    #save
    data.frame(voxel = voxel, coef = coef, error = error, tstat = tstat, pval = pval, r2 = r2)
  }
  
  #Define voxel names
  voxels <- setdiff(colnames(data), colnames(metadata))
  
  #Apply function, time its execution, and convert results to dataframe
  start <- Sys.time()
  results_list <- lapply(voxels, linear_model, data = data)
  results_df <- do.call(rbind, results_list)
  
  end <- Sys.time()
  model_time <- end - start
  
  #Save to your computer
  write.csv(results_df, "linear_model.csv", row.names = FALSE)
  
The result is a dataframe with as many rows as the original mask had voxels; for each voxel, there is the β coefficient and its error, the t-statistic, p-value, and partial R2 for the term of interest in your model (in this example, age). The line of code for estimating the partial R2 does so manually, but there are many other packages with functions that support doing this automatically, including sensemakr. Users may add whatever functions they like to estimate additional model parameters. 


  Example 2: T-test for FA ~ sex.
================================

.. code-block:: R
  
  #Load the compute.es library for estimating Cohen's d effect size measure
  library(compute.es)
  
  #Set group sizes for estimation of Cohen's d
  n1 = length(which(data$Sex == 1))
  n2 = length(which(data$Sex == 2))
  
  #Write function
  ttest_model <- function(voxel, data) {
    
    message("Voxel ", match(voxel, voxels), " of ", length(voxels))
    
    model <- t.test(formula = as.formula(paste0(voxel, " ~ sex")), data = data) #modify with your variable name
    
    #extract statistics for the t-test
    tstat <- model$statistic
    error <- model$stderr
    pval <- model$p.value
    d <- tes(tstat, n.1 = n1, n.2 = n2)$d 
    
    #estimate log2FC
    k1 <- mean(log2(data[[voxel]][data$sex == "1"]), na.rm = TRUE)
    k2 <- mean(log2(data[[voxel]][data$sex == "2"]), na.rm = TRUE)
    log2fc <- k2 - k1
    
    #save
    data.frame(voxel = voxel, tstat = tstat, error = error, pval = pval, d = d, log2fc = log2fc)
  }
  #Define voxel names
  voxels <- setdiff(colnames(data), colnames(metadata))
  
  #Apply function, time its execution, and convert results to dataframe
  start <- Sys.time()
  results_list <- lapply(voxels, ttest_model, data = data)
  results_df <- do.call(rbind, results_list)
  
  end <- Sys.time()
  model_time <- end - start
  
  #Save to your computer
  write.csv(results_df, "ttest.csv", row.names = FALSE)

The result is a dataframe with as many rows as the original mask had voxels; for each voxel, there is the t-statistic, standard error, p-value, Cohen’s d effect size, and log2 fold-change for the t-test. Cohen’s d is estimated using the tes function from the compute.es R package, and shows one example of how tools from other packages can be incorporated into our workflow to estimate model parameters not typically available in neuroimaging analyses. The log2 fold-change will be used later in this tutorial to build a volcano plot. If you are not interested in these effect size measures for your t-test, we recommend commenting out or removing those lines of code, as it slows down the overall function.


Example 3: Generalised additive model for FA ~ s(age) adjusted for sex
=======================================================================
  
This is just one interesting example of how tools from other packages can be incorporated into our workflow to apply whole types of statistical models not typically available in neuroimaging analyses. Generalised additive models (GAMs) are a popular type of non-linear model, most commonly implemented in R with the gam function from the mgcv package. Typically, whenever your data structure allows you to apply a linear model, you can also apply a GAM, and vice versa, whereby the effective degrees of freedom (EDF) will quantify the nonlinearity of the relationship in your data. Although a custom function can be written to estimate the GAM, a simpler approach is just to add one line of code to our linear model function, thereby fitting both linear and nonlinear models to the same data. The only difference between the linear model and the GAM is that, in the latter, there is a nonlinear smoothing spline added to our variable of interest, in this example age. Additions to our code for fitting a linear model are indicated with the comment #new for GAM.

.. code-block:: R  
  
  #Load the mgcv library for fitting a GAM
  library(mgcv)
  
  #Write function for linear model and GAM (additions are indicated)
  linear_model_and_GAM <- function(voxel, data) {
    
    message("Voxel ", match(voxel, voxels), " of ", length(voxels))
    
    model <- lm(formula = as.formula(paste0(voxel, " ~ age + sex")), data = data) #modify with your variable names
    gam <- gam(formula = as.formula(paste0(voxel, " ~ s(age) + sex")), data = data) #new for GAM, modify with your variable names
    
    coef <- summary(model)$coefficients[2,1]
    error <- summary(model)$coefficients[2,2]
    tstat <- summary(model)$coefficients[2,3]
    pval <- coef(summary(model))[2, 4]
    edf <- summary(gam)$edf #new for GAM
    pval_gam <- summary(gam)$s.p #new for GAM
    r2_lm <- summary(model)$adj.r.squared #new for GAM
    r2_gam <- summary(gam)$r.sq #new for GAM
    
    #save
    data.frame(voxel = voxel, coef = coef, error = error, tstat = tstat, pval = pval,
               edf = edf, pval_gam = pval_gam, r2_lm = r2_lm, r2_gam = r2_gam) #new for GAM
  }
  
  #Define voxel names
  voxels <- setdiff(colnames(data), colnames(metadata))
  
  #Apply function, time its execution, and convert results to dataframe
  start <- Sys.time()
  results_list <- lapply(voxels, linear_model_and_GAM, data = data)
  results_df <- do.call(rbind, results_list)
  
  end <- Sys.time()
  model_time <- end - start
  
  #Save to your computer
  write.csv(results_df, "linear_model_and_GAM.csv", row.names = FALSE)

The result is a dataframe with as many rows as the original mask had voxels; for each voxel, there is the β coefficient and its error, the t-statistic, partial p-value, and full model R2 for the linear model, and the EDF, partial p-value, and full model R2 for the nonlinear (generalised additive) model, to facilitate comparison between both models.
Important note on adjustment of p-values for multiple testing. Although the examples in this tutorial do extract nominal p-values from statistical models, the emphasis is more so on effect sizes. If the user wishes to apply hypothesis tests and make statistical inferences based on frequentist p-value thresholds, we strongly urge you to continue to tutorial 2: Adjustment of p-values by threshold-free cluster enhancement (TFCE). Although it is possible in principle to simply extract p-values from the parametric models described above, and adjust these for multiple testing to correct the family-wise error or false discovery rates by traditional methods based on number of tests (e.g., Bonferroni or Benjamini-Hochberg), this is not recommended for neuroimaging data, in which the multiple tests are spatially dependent. P-values should be estimated by permutation testing and corrected by a method that considers the spatial dependency of the voxels, such as the cluster-mass or threshold-free cluster enhancement (TFCE) methods commonly applied to MRI data in NIfTI format. This is outlined in tutorial 2.

*************************
Visualising your results.
**************************
  
Now that you have the results from your statistical models saved in tabular format, we can make some plots and transform the results back into a NIfTI file for visualisation in the brain. Exactly what plots we choose depends on our data and our preferences - we show examples below for a volcano plot and a density plot. These examples use only ggplot2, but experienced R users are welcome to use any packages they like. In both cases, after defining the mapping of the plot with the ggplot function, all subsequent lines of code are entirely modifiable, as they just set aesthetic properties. Different plots are shown in some of the other tutorials.
A volcano plot is, in principle, a scatterplot of effect sizes (x-axis) vs p-values (y-axis), the latter typically on a -log10 scale. The most common effect size to display on the x-axis, in cases of a two-group comparison such as cases vs controls, is the log2 fold-change. We previously included the following code in the T-test function to estimate log2 fold-change in our FA ~ sex (male vs female) example:

.. code-block:: R
  
  #estimate log2FC
    k1 <- mean(log2(data[[voxel]][data$sex == "1"]), na.rm = TRUE)
    k2 <- mean(log2(data[[voxel]][data$sex == "2"]), na.rm = TRUE)
    log2fc <- k2 - k1

The code below will build a volcano plot from our male vs female example, where each point on the plot represents the test results from one voxel. Note that you can make similar plots with different kinds of effect size measures. Wait a few seconds for it to render…
plot_data <- read.csv("ttest.csv")

.. code-block:: R

  plot_data %>% 
    mutate(effect = case_when(pval < 0.05  & log2fc > 0 ~ "Increase", pval < 0.05  & log2fc < 0 ~ "Decrease", TRUE ~ "Spurious")) %>% 
    ggplot(., aes(x = log2fc, y = -log10(pval), colour = effect, size = effect)) + 
    geom_point(alpha = 0.65) +
    labs(x = expression(log[2]("Fold change")), y = expression(-log[10]("p-value"))) +
    geom_hline(yintercept = -log10(0.05), linetype="dashed", colour = "black", alpha = 0.5, size = 0.5) +
    annotate("text", label = "p < 0.05", x=0, y=-log10(0.025), size = 3, alpha = 0.5) +
    scale_colour_manual(values = c("#57A3D6", "#c4193b", "grey")) +
    scale_size_manual(values = c(1, 1, 0.1), guide = "none") +
    theme(plot.background = element_blank(), panel.background = element_blank(), legend.position = "none")
 
Save your volcano plot.
--------------------------------------------------------------

.. code-block:: R

  ggsave("volcano_plot.png", units = "px", width = 1500, height = 1500) #modify dimensions if you want
  A density plot is one nice way to show the distribution of effect sizes when you’ve done many tests. In this example, we will take the results of our linear and generalised additive models for FA ~ age (+ sex), and plot the distribution of R2 values from both models. Note once again that you could make similar plots with different kinds of effect size measures, such as the coefficient.
  plot_data <- read.csv("linear_model_and_GAM.csv") %>% 
    pivot_longer(cols = c(r2_lm, r2_gam), names_to = "model")
  
  plot_data %>% 
    ggplot(., aes(x=value, fill = model, colour = model)) +
    geom_density(alpha = 0.3, linewidth = 1.5) +
    scale_fill_manual(values = c("#FE9A37", "#7C86FF"), labels = c("Linear model", "Generalised additive model")) +
    scale_colour_manual(values = c("#FE9A37", "#7C86FF"), labels = c("Linear model", "Generalised additive model")) +
    labs(x = expression(R^2), y = "Density") +
    xlim(-0.05, NA) +
    theme(panel.background = element_blank(), plot.background = element_blank(),
          legend.position = c(0.65, 0.8), legend.title = element_blank(), legend.background = element_blank()) 
 
Save your density plot.
--------------------------------------------------------------

.. code-block:: R
  
  ggsave("density_plot.png", units = "px", width = 1500, height = 1500) #modify dimensions if you want
  The last thing to do is transform our results back into NIfTI files and save these onto our computer for visualisation. First, create a skifti object that matches the one we began this tutorial with, except that the data element is the results dataframe from one of our statistical models.
  tabular_results <- as.matrix(t(results_df[-1]))
  skifti_results <- c(skifti[names(skifti) != "data"], list(data = tabular_results))
 
The refdata element of skifti_results should be the file path from your current working directory to the MRI mask file used to create the skifti data. You can check this with str(skifti_results). This may not always be the case depending on your working directory, so to avoid the error, “Error: Failed to read image from path /path/to/mask.nii.gz”, we can set this directly.

.. code-block:: R
  
  skifti_results$refdata <- "DTI_FA_skeleton_mask.nii.gz" #modify filepath to your mask

Convert to NIfTI using Skifti2Nifti from skiftiTools.
===========================================================

.. code-block:: R
  
  nifti_results <- Skifti2Nifti(skifti_results)

Write the results onto your computer using writeNifti from the RNifti package. To save any given results column as a single-volume NIfTI, for example only the t-statistic or log2 fold change, then run the following line of code, but modify the index number and output filename appropriately:
library(RNifti)

.. code-block:: R

  writeNifti(nifti_results[[1]], "tstat.nii.gz")
  writeNifti(nifti_results[[5]], "log2fc.nii.gz") 
 
Example of voxel-wise log2 fold change in the TBSS skeleton.
--------------------------------------------------------------

Computational requirements:
* R programming is always more user-friendly when using an integrated development environment such as RStudio. Please note that, although smaller than their corresponding NIfTI files, skifti files are still quite large. The exact size depends on the number of participants/rows and voxel/columns, but is approximately 250 MB per 100 scans with a mask of 150,000 voxels. This means that simply reading the dataset into your environment at the start of your session may take quite a bit of memory, and many operations require holding a copy of the dataset in memory, too. If, for example, your study includes 500 scans, then you will need approximately 1.25 GB to read the skifti file and at least that much again to perform most operations. Most standard desktop computers will have considerably more than that, but we strongly recommend removing intermediate objects from your environment, not running simultaneous R sessions with skifti files open in each, and minimising the number of other applications running in the background to increase the amount of available memory.
* All of the operations in this tutorial are computationally lightweight - they will run on a single CPU core with only a few GB of memory. Nevertheless, looping the statistical models over so many voxels can take a few hours. If you need your results sooner, and if you have multiple cores at your disposal, we recommend parallelising, whereby you send a few thousand voxels to each core and merge the results - this can reduce the computation time down to minutes.

