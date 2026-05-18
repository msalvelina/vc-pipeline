configfile: "config.yaml"

import os
import subprocess

os.environ["LD_LIBRARY_PATH"] = "/home/dell/miniconda3/pkgs/gsl-2.7-he838d99_0/lib:/home/dell/miniconda3/pkgs/libdeflate-1.22-h5eee18b_0/lib:/home/dell/miniconda3/pkgs/htslib-1.23-h566b1c6_0/lib:/home/dell/miniconda3/pkgs/libopenblas-0.3.33-pthreads_h94d23a6_0/lib:/home/dell/miniconda3/pkgs/libcblas-3.11.0-7_h0358290_openblas/lib:" + os.environ.get("LD_LIBRARY_PATH", "")
BCFTOOLS = "/home/dell/clouds2025/bcftools_bin/bin/bcftools"

SAMPLE = list(config["samples"].keys())[0]
REF = config["reference"]["fasta"]
GFF = config["reference"]["gff"]
R1 = config["samples"][SAMPLE]["reads1"]
R2 = config["samples"][SAMPLE]["reads2"]
PARAMS = config["params"]

REF_BASE = os.path.splitext(os.path.splitext(os.path.basename(REF))[0])[0]
GFF_BASE = os.path.splitext(os.path.splitext(os.path.basename(GFF))[0])[0]
R1_BASE = os.path.basename(R1)
R2_BASE = os.path.basename(R2)

rule all:
    input:
        "results/annotated.vcf",
        "results/result.tsv"

rule qc_trimming:
    input:
        r1=R1,
        r2=R2
    output:
        r1="results/trimmed_" + R1_BASE,
        r2="results/trimmed_" + R2_BASE,
        html="results/qc/fastp.html",
        json="results/qc/fastp.json"
    threads: PARAMS["threads"]
    shell:
        """
        mkdir -p results/qc
        fastp -i {input.r1} -I {input.r2} \
            -o {output.r1} -O {output.r2} \
            -h {output.html} -j {output.json} \
            --thread {threads}
        """

rule decompress_reference:
    input:
        REF
    output:
        "results/" + REF_BASE + ".fna"
    shell:
        """
        gunzip -kcf {input} > {output}
        """

rule decompress_gff:
    input:
        GFF
    output:
        "results/" + GFF_BASE + ".gff"
    shell:
        """
        gunzip -kcf {input} > {output}
        """

rule fix_gff:
    input:
        "results/" + GFF_BASE + ".gff"
    output:
        "results/" + GFF_BASE + ".fixed.gff"
    shell:
        """
        python3 gff_fix.py --input {input} --output {output}
        """

rule index_reference:
    input:
        "results/" + REF_BASE + ".fna"
    output:
        touch(expand("results/{idx}", idx=[REF_BASE + ".fna." + ext for ext in ["amb", "ann", "bwt", "pac", "sa"]]))
    shell:
        """
        bwa index {input}
        touch -c {output}
        """

rule align_reads:
    input:
        ref="results/" + REF_BASE + ".fna",
        idx=expand("results/{idx}", idx=[REF_BASE + ".fna." + ext for ext in ["amb", "ann", "bwt", "pac", "sa"]]),
        r1="results/trimmed_" + R1_BASE,
        r2="results/trimmed_" + R2_BASE
    output:
        bam="results/aligned_sorted.bam"
    threads: PARAMS["threads"]
    shell:
        """
        bwa mem -t {threads} {input.ref} {input.r1} {input.r2} | samtools sort -o {output.bam}
        """

rule index_bam:
    input:
        "results/aligned_sorted.bam"
    output:
        "results/aligned_sorted.bam.bai"
    shell:
        """
        samtools index {input}
        """

rule call_variants:
    input:
        ref="results/" + REF_BASE + ".fna",
        bam="results/aligned_sorted.bam"
    output:
        vcf="results/raw_variants.vcf"
    shell:
        """
        {BCFTOOLS} mpileup -f {input.ref} -Ou {input.bam} | {BCFTOOLS} call --ploidy {PARAMS[ploidy]} -mv -Ov -o {output.vcf}
        """

rule annotate_variants:
    input:
        ref="results/" + REF_BASE + ".fna",
        gff="results/" + GFF_BASE + ".fixed.gff",
        vcf="results/raw_variants.vcf"
    output:
        vcf="results/annotated.vcf"
    shell:
        """
        {BCFTOOLS} csq -l -pm -f {input.ref} -g {input.gff} {input.vcf} -Ov -o {output.vcf}
        """

rule export_tsv:
    input:
        "results/annotated.vcf"
    output:
        "results/result.tsv"
    shell:
        """
        {BCFTOOLS} query -f '[%CHROM\\t%POS\\t%SAMPLE\\t%TBCSQ\\n]' {input} > {output}
        """