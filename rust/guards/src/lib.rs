//! The check of the inputs of the kernel `optimal_starts`, with a contract that Verus proves.
//!
//! The kernel needs inputs that meet `shapes_fit`. `check_shapes` accepts an input exactly when the input meets it. The
//! caller is not verified, so the function has no precondition: it returns an error for an input that the kernel cannot
//! use, and it never panics or overflows. A plain build erases the contract, so a program runs the code that Verus
//! proves.
use vstd::prelude::*;

verus! {

/// What the kernel needs: between 1 and `value_count` intervals, one choice for each value and each
/// interval, and an index arithmetic that does not overflow.
pub open spec fn shapes_fit(value_count: nat, interval_count: nat, choice_count: nat) -> bool {
    &&& 1 <= interval_count <= value_count
    &&& choice_count == interval_count * value_count
    &&& 4 * value_count <= usize::MAX
}

/// The condition of `shapes_fit` that an input breaks.
pub enum ShapeError {
    /// The number of intervals is not between 1 and the number of values.
    IntervalCount,
    /// The workspace does not hold one choice for each value and each interval.
    ChoiceCount,
    /// The index arithmetic of the kernel can overflow.
    TooManyValues,
}

/// Check the shapes that `optimal_starts` needs.
///
/// The result is `Ok` exactly for `shapes_fit`.
///
/// # Errors
///
/// The first broken condition, in the order of `ShapeError`.
pub const fn check_shapes(value_count: usize, interval_count: usize, choice_count: usize) -> (result: Result<
    (),
    ShapeError,
>)
    ensures
        result is Ok <==> shapes_fit(value_count as nat, interval_count as nat, choice_count as nat),
        result matches Err(ShapeError::IntervalCount) ==> !(1 <= interval_count <= value_count),
{
    if interval_count < 1 || interval_count > value_count {
        return Err(ShapeError::IntervalCount);
    }
    match interval_count.checked_mul(value_count) {
        Some(expected) if expected == choice_count => {},
        _ => return Err(ShapeError::ChoiceCount),
    }
    if value_count > usize::MAX / 4 {
        return Err(ShapeError::TooManyValues);
    }
    Ok(())
}

} // verus!
