# Snakemake Variant Calling Pipeline for Kubernetes

A Snakemake-based variant calling pipeline optimized for running in Kubernetes (tested on MiniKube).

## Pipeline Overview

This pipeline performs:
1. **QC & Trimming** - Quality control and trimming of paired-end reads using fastp
2. **Reference Preparation** - Decompression of reference genome and GFF annotations
3. **GFF Fixing** - Fix GFF annotations for compatibility with bcftools csq
4. **Indexing** - BWA indexing of reference genome
5. **Alignment** - Read alignment using BWA-MEM
6. **Variant Calling** - Variant calling using bcftools mpileup + call
7. **Annotation** - Variant annotation using bcftools csq
8. **Export** - Export results to TSV format

## Requirements

- **Kubernetes** (tested on MiniKube)
- **Docker** (for building the container image)
- **kubectl** (for deploying to Kubernetes)

### Tested On

- MiniKube v1.39.0
- Kubernetes v1.35.1
- Docker Desktop (Windows 11)
- Ubuntu 24.04 (base Docker image)

## Quick Start

### 1. Build the Docker image

```bash
minikube image build -t vc-snakemake:latest -f Dockerfile.snakemake .
```

### 2. Deploy to Kubernetes

```bash
kubectl apply -f k8s/job.yaml
```

### 3. Monitor the job

```bash
kubectl get pods
kubectl logs <pod-name>
```

### 4. Check results

When the job completes, check the logs for:
```
Pipeline completed successfully
```

## Project Structure

```
.
├── Snakefile           # Main Snakemake pipeline definition
├── config.yaml         # Pipeline configuration
├── gff_fix.py          # Helper script for GFF fixing
├── Dockerfile.snakemake # Docker image for Kubernetes
├── .dockerignore       # Docker build exclusions
├── data/               # Input data (reads and reference)
└── k8s/
    └── job.yaml        # Kubernetes Job definition
```

## Configuration

Edit `config.yaml` to modify:
- Sample files (reads)
- Reference genome (FASTA and GFF)
- Parameters (threads, ploidy, etc.)

## Input Data

The `data/` directory contains:
- `amp_res_1.fastq.gz` - Forward reads
- `amp_res_2.fastq.gz` - Reverse reads
- `GCF_000005845.2_ASM584v2_genomic.fna.gz` - Reference genome (E. coli)
- `GCF_000005845.2_ASM584v2_genomic.gff.gz` - Genome annotations

## Notes

- The pipeline uses hardcoded paths that are resolved inside the Docker container
- All required tools (bwa, samtools, bcftools, fastp) are installed in the Docker image
- No changes to Snakefile logic were made - only K8s adaptation
- Data is embedded in the Docker image for simplicity (no PV/PVC required)