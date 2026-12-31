#!/bin/bash
# scripts to prepare for ANTs TBSS
# create the IMAGELIST and CASELIST files
# Jetro J. Tuulari, 02 / 2024

# to create the namelist files; using single shell data
ls -d $PWD'/'out_dtifit_fsl_V1'/'sub*_FA.nii.gz > IMAGELIST_FA_ss.csv
ls -d $PWD'/'out_dtifit_fsl_V1'/'sub*_MD.nii.gz > IMAGELIST_MD_ss.csv

# to merge these files
paste -d , IMAGELIST_FA_ss.csv IMAGELIST_MD_ss.csv > IMAGELIST_ss.csv

# convert IMAGELIST .csv to docker compliant version
p=`pwd`   
sed "s:$p:/root/data:g" IMAGELIST_ss.csv > IMAGELIST_ss_docker.csv

# to create the namelist file for the ANTs TBSS pipeline
> CASELIST.txt # write an empty file first, important to provide a clean basis if the script is run multiple times
for i in `ls $PWD'/'out_dtifit_fsl_V1'/'sub*_FA.nii.gz | xargs -n 1 basename`
do
    IFS=., read -r prefix _ _ <<< $i;
    prefix2=${i%_fsl_ss_fit_ols_FA.nii.gz*}; 
    echo $prefix2 >> CASELIST.txt
done
# NED