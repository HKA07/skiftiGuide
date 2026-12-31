#!/bin/bash
# script to run FSL dtifit to preprocessed DTI data
# Jetro J. Tuulari, 02 / 2024, jjtuul@utu.fi

########################################################
###               DT MODEL FITS			     ###
########################################################

# USER adapt to your directory structure
dwidir="$PWD/derivatives/qsiprep"

# use the first argument to define the subject / scan id
subjid=$1

# USER adapt to your directory structure
outdir="$PWD/out_dtifit_fsl_V1"
mkdir -p $outdir 

echo "|||| Fitting DTI tensors with FSL ||||"

echo "|||| Preparing low b shell fit with FSL ||||"

# extract the selected DTI data to output folder to create a low shell B < 1000 data set
# USER adapt to filenaming convention
select_dwi_vols $dwidir'/'$subjid'/'ses-01'/'dwi'/'$subjid'_ses-01_space-T1w_desc-preproc_dwi.nii.gz' $dwidir'/'$subjid'/'ses-01'/'dwi'/'$subjid'_ses-01_space-T1w_desc-preproc_dwi.bval' $outdir/$subjid'_dwi_ss' 0 -db 1510 -obv $dwidir'/'$subjid'/'ses-01'/'dwi'/'$subjid'_ses-01_space-T1w_desc-preproc_dwi.bvec'
	
echo "|||| Unishell fit with OLS; creating the primary tensor images ||||"
	
# do the tensor fitting
# USER adapt to filenaming convention
# USER check that the your brain mask is correctly defined

dtifit -k $outdir/$subjid'_dwi_ss.nii.gz' -o $outdir/$subjid'_fsl_ss_fit_ols' -m $dwidir'/'$subjid'/'ses-01'/'dwi'/'$subjid*'-brain_mask.nii.gz' -r $outdir/$subjid'_dwi_ss.bvec' -b $outdir/$subjid'_dwi_ss.bval' --sse --save_tensor

# NED