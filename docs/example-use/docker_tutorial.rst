#############
Example Usage
#############


SkiftiTools is a containerised software for creating tabular subject-per-row voxel-wise neuroimaging data, and an accompanying R package for reading, writing, transforming, and converting these files. This page provides an example workflow using diffusion tensor imaging tract-based spatial statistics (TBSS) data, but it is important to note that skiftiTools is generalisable and also works for other (non-TBSS) neuroimaging data.


On this page, we describe how to go step-by-step from pre-processed diffusion-weighted imaging data to tabular (skifti) data, using the skiftiTools ``Docker`` container. This can alternatively be done using the skiftiTools R library - for more information, proceed to the :doc:`R Tutorials` section, specifically Tutorial 1. 


Depending on users’ level of experience with TBSS data, we provide three different starting points below:


**A. Pre-processed diffusion-weighted imaging data in BIDS format.**

**B. Diffusion tensors (e.g., an FA map per subject).**

**C. TBSS skeleton data (e.g., the 4D subject-per-volume all_FA_skeletonised.nii.gz).** (This is the data which is immediately ready for skiftiTools.)

Organise your data in `BIDS <https://bids.neuroimaging.io/index.html>`_ format (BIDS), for example: `Sample Dataset BIDS <https://openneuro.org/datasets/ds004097/versions/1.0.1>`_ 


A. Pre-processed diffusion-weighted imaging data in BIDS format.
******************************************************************


Step 1. Perform DTI fit (yield derived brain metrics)
=================================================================

Run DTIFIT with your raw data using :download:`this script <script_fsl_dtifit_single_shell_ols.sh>`


* We use FSL's FDT tools to do the DTI tensor fitting 

* The data sets are only allowed to include b values \< 1500 so that an ordinary least squares fit is guaranteed to work 

* Open the script and find locations tagged with "# USER ..."; modifications mainly pertain to defining directories and file naming  

 

STEP 1.1 example command that processes 1 participant :download:`Script <script_fsl_dtifit_single_shell_ols.sh>`

.. code-block:: bash

 sh script_fsl_dtifit_single_shell_ols.sh sub-NDARDD890AYU`

 
STEP 1.2 example command that processes several participants 

.. Note: you will need to edit the :download:`script <script_prep_ants_tbss_ols.sh>`. The sections that need modifications are tagged with " # USER ... " 


* Take special care to change the name of the input files based on your own subject naming system. Where the script says sub\*, change it to a pattern matching your own data ID codes.   

In this example, the "$/dwi_directory" should contain directories that carry the subject ID's. For example, in a BIDS-formatted directory structure::

 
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

For loop example:

.. code-block:: bash

 for file in $(ls ./dwi_directory); do 
  sh script_fsl_dtifit_single_shell_ols.sh $file 
 done 
 

STEP 2. Prepare the input files for the ANTs TBSS command 
==============================================================

* This step prepares files that are needed as inputs for step 3 

* This is done by listing the files from the standard output  


#Example command that creates the input files for the ANTs TBSS ``docker``:

.. code-block:: bash

 sh script_prep_ants_tbss_ols.sh 

:download:`Script available here <script_prep_ants_tbss_ols.sh>`

For more information on running TBSS with FSL & ANTS: `ANTS TBSS Repository <https://github.com/trislett/ants_tbss>`_ / `FSL TBSS User Guide <https://web.mit.edu/fsl_v5.0.10/fsl/doc/wiki/TBSS(2f)UserGuide.html>`_

 

 

B. Starting from Diffusion Tensors
*************************************


STEP 1: Getting the Data
=================================================================

Download the shell script under Download with a shell script from `TractoInferno Dataset <https://openneuro.org/datasets/ds003900/versions/1.1.1/download>`_ [3] 

STEP 2: Organising the Tutorial 
=================================================================

Extract the download options for 1st three items

.. code-block:: bash

 cat ds003900-1.1.1.sh | grep fa.nii.gz | head -3 > ds003900-1.1.1_example_for_skiftiTools.sh 

Subjects that are downloaded with only their FA NIfTI images 

.. image:: ../figures/fig_usage_1.png

STEP 3: Run ANTs TBSS on the data.
=================================================================

For this specific example data, use the :download: `script <tractinferno_prep_ants_tbss.sh>` and run it in the directory it was downloaded in. 

Then run the following ``Docker`` command, but make sure you use memory capacity based on the machine it is running on. ANTs registration is very memory-intensive, and the antsRegistrationSyNQuick.sh process can be force-killed. It is safer to use flags with the following parameters, although it might run a little slower because of single-threaded processing :command:`--cpus="1" --memory="4g" --ncpu 1` 

.. code-block:: bash

 docker run -it --cpus="1" --memory="4g" -v $(pwd):/root/data -v $(pwd)/out_ants_tbss_enigma_ss:/root/data/out_enigma haanme/ants_tbss:0.4.2 -i /root/data/IMAGELIST_ss_docker.csv -c /root/data/CASELIST.txt --modality FA --enigma --ncpu 1 -o /root/data/out_enigma 

Output in the terminal should look like this: 

.. image:: ../figures/fig_usage_2.png


STEP 4: Check TBSS output
=================================================================

Check the output created by the ants_tbss ``Docker``. The 📁out_ants_tbss_enigma_ss folder: 

.. image:: ../figures/fig_usage_3.png

The most important folder is 📁stats. Open it and make sure that you have the following::

 FA_combined_roi_avg.csv 
 
 FA_combined_roi.csv 
 
 all_FA_skeletonised.nii.gz 
 
 mean_FA_skeleton_mask.nii.gz 

If any of these files are missing, re-run the ``Docker``, or debug to see what went wrong. 


STEP 5: Run skiftiTools  
=================================================================

Rename the out_ants_tbss_enigma_ss to tbss to keep the directory structure clean. Run the following command in the directory above the 📁tbss folder:

.. Run::

 docker run --rm -v $(pwd):/data -it ashjoll/skiftitools:0.1.1 --path /data --outputpath /data/results --TBSSsubfolder tbss --scalar FA --name test 

To understand what each flag is doing, you can run:

.. code-block:: bash

 docker run --rm ashjoll/skiftitools:0.2.0 -h 

The skifti data file will be in the 📁results folder, named test_FA_Skiftidata.txt. 
 

C. Starting from TBSS processed skeletonised data
****************************************************

STEP 1: Getting the data
=================================================================

We created TBSS skeletons from the TractoInferno Dataset as used in Tutorial B. 

Make sure to have at least the following files in the 📁stats folder:: 
 
 /stats/all_FA_skeletonised.nii.gz 
 
 /stats/mean_FA_skeleton_mask.nii.gz 

STEP 2: Create subject selection file 
=================================================================

Run :download: `this script <make_subject_list.sh>` to create a text file that contains the subject IDs. 

STEP 3: Run skiftiTools 
=================================================================

Run the ``Docker`` command:: 

 docker run --rm -v /path/to/tbss/data/:/data ashjoll/skiftitools:0.2.0 --path /data --outputpath /data/results --TBSSsubfolder tbss --subjectsfile /data/subject_list.txt --scalars FA --name test --writemaskcoordinates Yes 

To understand what each flag is doing run::

 docker run --rm ashjoll/skiftitools:0.2.0 -h 
