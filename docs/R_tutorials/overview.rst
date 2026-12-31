#######################################
Welcome to the skiftiTools R tutorials!
#######################################
  
skiftiTools is a containerised software for creating tabular subject-per-row voxel-wise neuroimaging data, and an accompanying R package for reading, writing, transforming, and converting these files. Once you have created your large tabular dataset (the “skifti” file), you will be confronted with a huge number of possible analyses - this can be both exciting and intimidating, depending on your goals, previous experience, confidence with R programming, and computational resources. For this reason, we have created seven step-by-step R tutorials, to guide you through examples of different use cases that you can apply to your own dataset.
Each tutorial covers an entire analysis. It begins with reading the skifti file into RStudio, then typically uses two or more functions from the skiftiTools R package and other packages, plots the results using ggplot2 or base R, and finally writes/exports your results as tabular data, NIfTI files, and/or plots. All tutorials include notes, considerations, computational requirements, and an accompanying sample R script which you can run as it is or modify for your own needs, available for download at https://github.com/aaron-barron/skiftiTools-Tutorials. 
Although most of this content applies analysis over a tract-based spatial statistics (TBSS) white matter skeleton, skiftiTools is generalisable to any kind of neuroimaging data. Therefore, while the first five tutorials provide in-depth analysis using TBSS skeletons, the fifth and sixth tutorials are proofs of concept for voxel-wise analysis within an ROI, and using non-TBSS data, respectively; the analyses outlined in tutorials 1-5 can then be applied in both of these cases. 
We recommend all first-time users to go through tutorial 1, as this provides an example workflow and more detailed explanations of reading and writing files. After that, all tutorials are independent and can be approached in any order depending on your interests and requirements:

.. toctree::
   :maxdepth: 1
   
    1.	Linear models, t-tests, and generalised additive (non-linear) models. <Tutorial_1>
    2.	Adjustment of p-values by threshold-free cluster enhancement (TFCE). <Tutorial_2>
    3.	Voxel-wise elastic net regression. <Tutorial_3>
    4.	Voxel-to-voxel correlation matrices. <Tutorial_4>
    5.	Clustering and dimension reduction. <Tutorial_5>
    6.	Analysis within a region of interest. <Tutorial_6>
    7.	Using non-TBSS data. <Tutorial_7>

  
Have fun!

.. important::
If you use skiftiTools in your research, please cite the article [currently in revision].


