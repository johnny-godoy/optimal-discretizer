"""Exact k-means clustering of one-dimensional data.

``kmeans_1d`` sorts the values, lets the compiled kernel ``optimal_partition.optimal_starts`` find the contiguous
partition with the smallest sum of squared deviations, and maps the partition back to the order of the input. The
kernel follows the dynamic program of Grønlund et al. (2017), "Fast Exact k-Means, k-Medians and Bregman Divergence
Clustering in 1D" (arXiv:1701.07204), with SMAWK for each layer. ``proofs/papers/kmeans-1d/paper.typ`` proves, for the
Rust code of the kernel and in exact arithmetic, that the result is a global minimum of the k-means objective. The proof
does not cover floating point.
"""

import math
import sys

import attrs
import numpy as np
import numpy.typing as npt

from optimal_discretizer.core.exceptions import (
    EmptyInputError,
    InputShapeError,
    NonFiniteValueError,
    ParameterRangeError,
    ValueOverflowError,
)
from optimal_discretizer.domain.optimal_partition import optimal_starts

# The kernel adds the n values, and it squares the sum of the distances of an interval from the mean. The first sum is
# at most n * max(|value|), and the second sum is at most n * (max - min). The factor 2 leaves room for rounding.
_LARGEST_SUM = sys.float_info.max / 2
_LARGEST_SUM_TO_SQUARE = math.sqrt(sys.float_info.max) / 2


@attrs.frozen
class Clustering1D:
    """The result of ``kmeans_1d``.

    Attributes
    ----------
    labels: numpy.ndarray of int64, shape (n_samples,)
        The cluster of each value, in the order of the input. Cluster 0 holds the smallest values.
    centroids: numpy.ndarray of float64, shape (n_clusters,)
        The mean of each cluster, in increasing order.
    inertia: float
        The sum of squared distances from each value to the centroid of its cluster. It is 0 if the sum is smaller than
        the smallest ``float``, which is the case for values below about 1e-162.

    """

    labels: npt.NDArray[np.int64]
    centroids: npt.NDArray[np.float64]
    inertia: float


def _checked_values(values: npt.ArrayLike) -> npt.NDArray[np.float64]:
    """Convert the input to a one-dimensional array of finite float64 values.

    Parameters
    ----------
    values: array-like
        The input of ``kmeans_1d``.

    Returns
    -------
    numpy.ndarray of float64
        The values as a contiguous array.

    Raises
    ------
    InputShapeError
        If the input is not one-dimensional.
    EmptyInputError
        If the input has no values.
    NonFiniteValueError
        If a value is NaN or infinite.
    ValueOverflowError
        If the sums of the kernel can overflow.

    """
    array = np.ascontiguousarray(values, dtype=np.float64)
    if array.ndim != 1:
        raise InputShapeError(name="values", expected=1, actual=array.ndim)
    if array.size == 0:
        raise EmptyInputError(name="values")
    non_finite_count = int(np.count_nonzero(~np.isfinite(array)))
    if non_finite_count:
        raise NonFiniteValueError(name="values", count=non_finite_count)
    # A product of two Python floats that overflows is infinite, with no error and no warning.
    smallest, largest = float(array.min()), float(array.max())
    largest_sum = array.size * max(-smallest, largest)
    largest_distance_sum = array.size * (largest - smallest)
    if largest_sum > _LARGEST_SUM or largest_distance_sum > _LARGEST_SUM_TO_SQUARE:
        raise ValueOverflowError(name="values")
    return array


def _with_unit_magnitude(values: npt.NDArray[np.float64]) -> npt.NDArray[np.float64]:
    """Multiply the values by the power of two that puts the largest magnitude into [0.5, 1).

    The kernel squares the values, and the squares of values below about 1e-160 underflow to 0. A common factor does not
    change which partition is the best (``codeStarts_mul_le_clusterCost`` in ``proofs/``), and a power of two adds no
    rounding error, except to a value that is below about 1e-307 times the largest one.

    Parameters
    ----------
    values: numpy.ndarray of float64
        Finite values, at least one.

    Returns
    -------
    numpy.ndarray of float64
        The scaled values, in the same order.

    """
    _, exponent = math.frexp(float(np.abs(values).max()))
    return np.ldexp(values, -exponent)


def kmeans_1d(values: npt.ArrayLike, n_clusters: int) -> Clustering1D:
    """Cluster one-dimensional values into exactly ``n_clusters`` non-empty clusters with the smallest inertia.

    Each cluster is a run of consecutive values in sorted order. If the values hold fewer than ``n_clusters`` distinct
    numbers, some clusters hold equal values and have equal centroids, and the inertia is 0.

    Parameters
    ----------
    values: array-like of shape (n_samples,)
        Finite numbers. They need not be sorted. ``n_samples`` times the difference of the largest and the smallest
        value must be below about 6e153, because the algorithm squares it. Larger values raise ``ValueOverflowError``.
    n_clusters: int
        The number of clusters, between 1 and ``n_samples``.

    Returns
    -------
    Clustering1D
        The labels in the order of the input, the centroids in increasing order, and the inertia.

    Raises
    ------
    ParameterRangeError
        If ``n_clusters`` is not between 1 and the number of values.

    Examples
    --------
    >>> from optimal_discretizer import kmeans_1d
    >>> clustering = kmeans_1d([1.0, 10.0, 2.0, 11.0], n_clusters=2)
    >>> clustering.labels.tolist()
    [0, 1, 0, 1]
    >>> clustering.centroids.tolist()
    [1.5, 10.5]
    >>> clustering.inertia
    1.0

    """
    array = _checked_values(values)
    sample_count = array.size
    if not 1 <= n_clusters <= sample_count:
        raise ParameterRangeError(name="n_clusters", value=n_clusters, allowed=f"between 1 and {sample_count}")
    order = np.argsort(array, kind="stable")
    sorted_values = array[order]
    # NumPy allocates the workspace of the kernel, so that a workspace that does not fit raises MemoryError.
    choices = np.empty(n_clusters * sample_count, dtype=np.uintp)
    interval_starts = np.empty(n_clusters, dtype=np.uintp)
    optimal_starts(_with_unit_magnitude(sorted_values), choices, interval_starts)
    # A signed index type, because NumPy turns a mix of uintp and int into float64.
    starts = interval_starts.astype(np.intp)
    counts = np.diff(starts, append=sample_count)
    # The mean of a run of sorted values lies between its first and its last value. Rounding can push it out of that
    # range by an ulp, and then two clusters of equal values have centroids out of order. Clipping removes only the
    # rounding, and the clipped centroids are in order, because the runs are in order.
    first_values = sorted_values[starts]
    last_values = sorted_values[starts + counts - 1]
    centroids = np.clip(np.add.reduceat(sorted_values, starts) / counts, first_values, last_values)
    labels = np.empty(sample_count, dtype=np.int64)
    labels[order] = np.repeat(np.arange(n_clusters, dtype=np.int64), counts)
    inertia = float(np.square(array - centroids[labels]).sum())
    return Clustering1D(labels=labels, centroids=centroids, inertia=inertia)
