#############
Example Usage
#############


SkiftiTools is a containerised software for creating tabular subject-per-row voxel-wise neuroimaging data, and an accompanying R package for reading, writing, transforming, and converting these files. This page provides an example workflow using diffusion tensor imaging tract-based spatial statistics (TBSS) data, but it is important to note that skiftiTools is generalisable and also works for other (non-TBSS) neuroimaging data.


On this page, we describe how to go step-by-step from pre-processed diffusion-weighted imaging data to tabular (skifti) data, using the skiftiTools Docker container. This can alternatively be done using the skiftiTools R library - for more information, proceed to the R Tutorials section, specifically tutorial 1. 


Depending on users’ level of experience with TBSS data, we provide three different starting points below:


**A. Pre-processed diffusion-weighted imaging data in BIDS format.**

**B. Diffusion tensors (e.g., an FA map per subject).**

**C. TBSS skeleton data (e.g., the 4D subject-per-volume all_FA_skeletonised.nii.gz).** This is the data which is immediately ready for skiftiTools.

Organize your data in `BIDS<https://bids.neuroimaging.io/index.html>` format (BIDS), for example: `Sample Dataset BIDS<https://openneuro.org/datasets/ds004097/versions/1.0.1>` 


A. Pre-processed diffusion-weighted imaging data in BIDS format.
=================================================================

Step 1. Perform DTI fit (yield derived brain metrics) 

Run DTIFIT with your raw data using script_fsl_dtifit_single_shell_ols.sh 


* we use FSL's FDT tools to do the DTI tensor fitting 

* the data sets are only allowed to include b values \< 1500 so that ordinary least squares fit is quaranteed to work 

* open the script and find locations tagged with "# USER ...", modification mainly pertain to defining directories and filenaming  

 

## STEP 1.1 example command that processes 1 participant 

 

``` 

sh script_fsl_dtifit_single_shell_ols.sh sub-NDARDD890AYU 

 

``` 

 
## STEP 1.2 example command that processes several participants 

 

.. Note: you will need to edit script 'script_prep_ants_tbss_ols.sh' the sections that need modfications are tagged with " # USER ... " 

 

* Take special care to change the name of the input files based on your own subject naming system. Where the script says sub\*, change to a pattern matching your own ID codes.   

``` 

In this example the "$/dwi_directory" should contain directories that carry the subject ID's. For example in a BIDS formatted directory structure::

 

ls $/dwi_directory 

   |-sub-NDARDD890AYU 

   |---anat 

   |---figures 

   |---ses-01 

   |-----anat 

   |-----dwi # directory containing the input data 

   |-sub-NDARDD110011 

   |---anat 

   |---figures 

   |---ses-01 

   |-----anat 

   |-----dwi # directory containing the input data 

 

.... etc.  

 

``` 

 

``` 

# for loop example::

 for file in $(ls ./dwi_directory) 
 do 
  sh script_fsl_dtifit_single_shell_ols.sh $file 
 done 
 

## STEP 2. Prepare the input files for the ANTs TBSS command 

* this step prepares files that are needed as inputs for step 3 

* this is done by listing the files from the standard output  


## example command that creates the input files for the ANTs TBSS docker::

 

``` 

sh script_prep_ants_tbss_ols.sh 

 

For more information on running TBSS with FSL & ANTS: TBSS Repository / FSL TBSS User Guide 

 

 

B. Starting from Diffusion Tensors
===================================

 

## STEP 1: Getting the Data 

Download shell script under Download with a shell script from `TractoInferno Dataset<https://openneuro.org/datasets/ds003900/versions/1.1.1/download>` [3] 

STEP 2: Organizing the Tutorial 

Extract the download options for 1st three items::

cat ds003900-1.1.1.sh | grep fa.nii.gz | head -3 > ds003900-1.1.1_example_for_skiftiTools.sh 

Subjects that are downloaded with only their FA nifti images 

.. image:: figures/fig_usage_1.png.png

## STEP 3: Run ANTs TBSS on the data. 

For this specific example data, use the script tractinferno_prep_ants_tbss.sh and run it in the directory it is downloaded in. 

Then, run the following ``Docker`` command, but make sure that you are using memory capacity based on the machine it is running on. ANTs registration is very memory-intensive and the antsRegistrationSyNQuick.sh process can be force killed. It is safer to use flags with the following parameters, although it might run a little slower because of single-threaded processing::

 --cpus="1" --memory="4g" --ncpu 1 
 
 docker run -it --cpus="1" --memory="4g" -v $(pwd):/root/data -v $(pwd)/out_ants_tbss_enigma_ss:/root/data/out_enigma haanme/ants_tbss:0.4.2 -i /root/data/IMAGELIST_ss_docker.csv -c /root/data/CASELIST.txt --modality FA --enigma --ncpu 1 -o /root/data/out_enigma 

Output in the terminal should look like this: 

.. image:: figures/fig_usage_2.png


## STEP 4: Check TBSS output  

Check the output created by the ants_tbss Docker. The out_ants_tbss_enigma_ss folder: 

.. image:: figures/fig_usage_3.png

Description automatically generated 

The most important folder is stats. Open it and make sure that you have the following: 

FA_combined_roi_avg.csv 

FA_combined_roi.csv 

all_FA_skeletonised.nii.gz 

mean_FA_skeleton_mask.nii.gz 

If any of these files are missing, re-run the Docker, or debug to see what went wrong. 


## STEP 5: Run skiftiTools  

Rename the out_ants_tbss_enigma_ss to tbss to keep the directory structure clean. 

Run run the following command in the directory above the tbss folder: 

docker run --rm -v $(pwd):/data -it ashjoll/skiftitools:0.1.1 --path /data --outputpath /data/results --TBSSsubfolder tbss --scalar FA --name test 

To understand what each flag is doing, you can run: 

docker run --rm ashjoll/skiftitools:0.1.1 -h 

The skifti data file will be in the results folder, named test_FA_Skiftidata.txt. 

Although this file contains only 3 subjects, it can still be difficult to open in Excel/Numbers, etc, due to a lot of data. You can open it in R Studio with the following code: 

library(data.table) 

skifti <- fread("/path/to/text/file", header = FALSE, skip = 8) 

(The first few lines in the text file will have metadata that we don’t need, hence skip = 8). 

colnames(skifti) <- c("SubjectID", paste0("V", 1:(ncol(skifti)-1))) 

The tabular data should look like this: 

A screenshot of a graph

Description automatically generated 

The picture does not display all the columns; there will be many. The V1, V2, V3… are the mean FA in each white matter ROI for each subject. 

STEP 6: Statistics ready data 

Perform any kind of complex statistical analysis using this dataset. 

 

Starting from TBSS processed skeletonized data (current B until step 5) 

 

STEP 1: Getting the data 

We created TBSS skeletons from the TractoInferno Dataset as used in Tutorial B. 

Make sure to have at least the following files in the stats folder: 

/stats/all_FA_skeletonised.nii.gz 

/stats/mean_FA_skeleton_mask.nii.gz 

STEP 2: Create subject selection file 

Run make_subject_list.sh to create a text file that contains the subject IDs. 

STEP 3: Run skiftiTools 

Run the docker command: 

docker run --rm -v /path/to/tbss/data/:/data ashjoll/skiftitools:0.2.0 --path /data --outputpath /data/results --TBSSsubfolder tbss --subjectsfile /data/subject_list.txt --scalars FA --name test --writemaskcoordinates Yes 

To understand what each flag is doing, run: 

docker run --rm ashjoll/skiftitools:0.2.0 -h 
