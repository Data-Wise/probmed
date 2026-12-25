# Stop when an SEM fixes the a or the b path

MBCO refits both equations with free paths, so its limits would belong
to another model. The refit check misses this when the free estimate
happens to equal the fixed value. A fixed path has sampling variance 0.

## Usage

``` r
.mbco_fixed_path_stop(extract)
```
