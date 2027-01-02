//! The Python module `optimal_discretizer.domain.optimal_partition`. It checks NumPy arrays and calls the kernel.
//!
//! This crate is not translated to Lean, so it does no arithmetic. `check_shapes` of `rust/guards`, whose contract
//! Verus proves, accepts exactly the sizes that the Lean theorems about `optimal_starts` of `rust/kernels` assume.
#![expect(
    clippy::needless_pass_by_value,
    reason = "PyO3 extracts each argument of a Python function as an owned value"
)]

use numpy::{PyReadonlyArray1, PyReadwriteArray1};
use optimal_discretizer_guards::{check_shapes, ShapeError};
use pyo3::exceptions::PyValueError;
use pyo3::prelude::*;

/// The message of the `ValueError` for a shape that the kernel cannot use.
const fn message(error: &ShapeError) -> &'static str {
    match error {
        ShapeError::IntervalCount => "the number of intervals must be between 1 and the number of values",
        ShapeError::ChoiceCount => "choices must hold one entry for each value and each interval",
        ShapeError::TooManyValues => "the number of values is too large for the index arithmetic of the kernel",
    }
}

/// Write the start of each interval of the best partition into `starts`, and return its sum of squared deviations.
///
/// `sorted_values` holds finite numbers in increasing order, and the length of `starts` is the number of intervals.
/// `choices` is the workspace for the walk back, with one entry for each value and each interval. The caller allocates
/// it, so that a workspace that does not fit in the memory raises `MemoryError` in Python. The function releases the
/// GIL. It raises `TypeError` for an array that is not contiguous, and `ValueError` for a shape that the kernel cannot
/// use.
#[pyfunction]
fn optimal_starts(
    python: Python<'_>,
    sorted_values: PyReadonlyArray1<'_, f64>,
    mut choices: PyReadwriteArray1<'_, usize>,
    mut starts: PyReadwriteArray1<'_, usize>,
) -> PyResult<f64> {
    let value_slice = sorted_values.as_slice()?;
    let choice_slice = choices.as_slice_mut()?;
    let start_slice = starts.as_slice_mut()?;
    check_shapes(value_slice.len(), start_slice.len(), choice_slice.len())
        .map_err(|error| PyValueError::new_err(message(&error)))?;
    Ok(python.detach(|| optimal_discretizer_kernels::optimal_starts(value_slice, choice_slice, start_slice)))
}

/// The compiled kernel of 1-D k-means: the dynamic program over contiguous intervals, with SMAWK for each layer.
#[pymodule(gil_used = false)]
fn optimal_partition(module: &Bound<'_, PyModule>) -> PyResult<()> {
    module.add_function(wrap_pyfunction!(optimal_starts, module)?)
}
