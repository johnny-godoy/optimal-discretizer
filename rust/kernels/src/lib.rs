//! The kernel of 1-D k-means: the dynamic program over contiguous intervals, with SMAWK for each layer.
//!
//! `optimal_starts` partitions sorted values into contiguous, non-empty intervals with the smallest sum of squared
//! deviations from the interval means. It follows the dynamic program of Grønlund et al. (2017, arXiv:1701.07204):
//!
//! ```text
//! cost[0][row] = interval_cost(0, row)
//! cost[layer][row] = min over column in [layer, row] of cost[layer - 1][column - 1] + interval_cost(column, row)
//! ```
//!
//! The matrix of layer `layer` has the rows and the columns `layer .. value_count`. Its entry is the sum above for
//! `column <= row`, and infinity for `column > row`. SMAWK finds the leftmost minimum of each row of that matrix.
//!
//! The code is generic over `Scalar`, so one translation to Lean covers each type of number. Two Lean theorems of
//! `proofs/OptimalDiscretizerProofs/Kernels/Optimality.lean` cover the function `optimal_starts`. With real numbers, no
//! clustering of the values costs less than the result (`optimal_starts_optimal`). With `f64`, the function does not
//! fail (`optimal_starts_float_total`). No theorem bounds the rounding error of `f64`.
//!
//! Keep each function in the subset that Aeneas accepts: loops with indices, slices and `Vec`, and no early return
//! inside a loop.
#![expect(
    clippy::arithmetic_side_effects,
    clippy::indexing_slicing,
    reason = "check_shapes of rust/guards bounds each size, and a Result for each index would hide the algorithm"
)]

/// The numbers that the kernel computes with.
pub trait Scalar: Copy {
    /// The number zero.
    fn zero() -> Self;
    /// A number that is larger than each finite number.
    fn infinity() -> Self;
    /// The number that is equal to a count.
    fn from_count(count: usize) -> Self;
    /// The sum of two numbers.
    #[must_use]
    fn plus(self, other: Self) -> Self;
    /// The difference of two numbers.
    #[must_use]
    fn minus(self, other: Self) -> Self;
    /// The product of two numbers.
    #[must_use]
    fn times(self, other: Self) -> Self;
    /// The quotient of two numbers.
    #[must_use]
    fn divided_by(self, other: Self) -> Self;
    /// Tests if the number is strictly smaller than another number.
    fn is_less(self, other: Self) -> bool;
}

impl Scalar for f64 {
    fn zero() -> Self {
        0.0
    }

    fn infinity() -> Self {
        Self::INFINITY
    }

    #[expect(
        clippy::as_conversions,
        clippy::cast_possible_wrap,
        clippy::cast_precision_loss,
        reason = "a count of values in memory is below 2^53, so both conversions are exact"
    )]
    fn from_count(count: usize) -> Self {
        // x86-64 converts a signed integer with one instruction and an unsigned integer with a branch.
        count as isize as Self
    }

    fn plus(self, other: Self) -> Self {
        self + other
    }

    fn minus(self, other: Self) -> Self {
        self - other
    }

    fn times(self, other: Self) -> Self {
        self * other
    }

    fn divided_by(self, other: Self) -> Self {
        self / other
    }

    fn is_less(self, other: Self) -> bool {
        self < other
    }
}

/// The boundary before one of the sorted values, or after the last one.
///
/// The boundary with the index `position` has `position` values before it. One boundary holds all that a matrix entry
/// reads about it, so an entry reads two places in memory.
pub struct Boundary<Number> {
    /// The sum of the centered values before the boundary.
    pub sum: Number,
    /// The sum of the squares of the centered values before the boundary.
    pub square_sum: Number,
    /// The smallest cost of the values before the boundary with the intervals of the layer before.
    pub cost: Number,
}

/// The sum of squared deviations from the mean of the sorted values `first ..= last`.
#[must_use]
pub fn interval_cost<Number: Scalar>(boundaries: &[Boundary<Number>], first: usize, last: usize) -> Number {
    let count = Number::from_count(last - first + 1);
    let total = boundaries[last + 1].sum.minus(boundaries[first].sum);
    let square_total = boundaries[last + 1].square_sum.minus(boundaries[first].square_sum);
    let cost = square_total.minus(total.times(total).divided_by(count));
    // Rounding can make the difference of two prefix sums a little negative. The exact value is never negative.
    if Number::zero().is_less(cost) {
        cost
    } else {
        Number::zero()
    }
}

/// The entry of the matrix of a layer: the cost of the values `0 ..= row` when the last interval starts at `column`.
#[must_use]
pub fn matrix_entry<Number: Scalar>(boundaries: &[Boundary<Number>], row: usize, column: usize) -> Number {
    if column > row {
        Number::infinity()
    } else {
        boundaries[column].cost.plus(interval_cost(boundaries, column, row))
    }
}

/// Tests if the entry of `column` is strictly smaller than the entry of `other` in the row `row`.
#[must_use]
pub fn is_better<Number: Scalar>(boundaries: &[Boundary<Number>], row: usize, column: usize, other: usize) -> bool {
    matrix_entry(boundaries, row, column).is_less(matrix_entry(boundaries, row, other))
}

/// The number of kept columns that stay when REDUCE compares them with `column`.
///
/// The last kept column goes while `column` is strictly better in the row of its position.
#[must_use]
pub fn surviving_count<Number: Scalar>(
    boundaries: &[Boundary<Number>],
    first_row: usize,
    row_step: usize,
    kept: &[usize],
    kept_count: usize,
    column: usize,
) -> usize {
    let mut count = kept_count;
    while count > 0 && is_better(boundaries, first_row + row_step * (count - 1), column, kept[count - 1]) {
        count -= 1;
    }
    count
}

/// REDUCE: write at most one column for each row to the start of `kept`, and return their number.
///
/// The kept columns hold the leftmost minimum of each row. A column goes only where a later column is strictly better.
#[must_use]
pub fn reduce<Number: Scalar>(
    boundaries: &[Boundary<Number>],
    first_row: usize,
    row_step: usize,
    columns: &[usize],
    kept: &mut [usize],
) -> usize {
    let mut kept_count = 0;
    let mut column_index = 0;
    while column_index < columns.len() {
        let column = columns[column_index];
        kept_count = surviving_count(boundaries, first_row, row_step, kept, kept_count, column);
        if kept_count < kept.len() {
            kept[kept_count] = column;
            kept_count += 1;
        }
        column_index += 1;
    }
    kept_count
}

/// The best column of a row between two kept columns, and the position of the second one.
///
/// The scan starts at `start_position`. It ends at `stop_column`, or at the last kept column.
#[must_use]
pub fn scan_row<Number: Scalar>(
    boundaries: &[Boundary<Number>],
    row: usize,
    kept: &[usize],
    start_position: usize,
    stop_column: usize,
) -> (usize, usize) {
    let mut position = start_position;
    let mut best_column = kept[position];
    let mut best_value = matrix_entry(boundaries, row, best_column);
    while position + 1 < kept.len() && kept[position] != stop_column {
        position += 1;
        let column = kept[position];
        let value = matrix_entry(boundaries, row, column);
        if value.is_less(best_value) {
            best_value = value;
            best_column = column;
        }
    }
    (best_column, position)
}

/// INTERPOLATE: write the leftmost minimum of each row at an even position into `argmin`.
///
/// It lies between the minima of the two neighbour rows, which are at odd positions.
pub fn interpolate<Number: Scalar>(
    boundaries: &[Boundary<Number>],
    first_row: usize,
    row_step: usize,
    row_count: usize,
    kept: &[usize],
    argmin: &mut [usize],
) {
    let mut position = 0;
    let mut row_position = 0;
    while row_position < row_count {
        let row = first_row + row_step * row_position;
        let stop_column = if row_position + 1 < row_count { argmin[row + row_step] } else { kept[kept.len() - 1] };
        let (best_column, next_position) = scan_row(boundaries, row, kept, position, stop_column);
        argmin[row] = best_column;
        position = next_position;
        row_position += 2;
    }
}

/// SMAWK: write the leftmost minimum column of each row into `argmin[row]`.
///
/// The rows are `first_row + row_step * position` for each `position` in `0 .. row_count`. The columns increase.
pub fn smawk<Number: Scalar>(
    boundaries: &[Boundary<Number>],
    first_row: usize,
    row_step: usize,
    row_count: usize,
    columns: &[usize],
    argmin: &mut [usize],
) {
    if row_count > 0 {
        let mut kept = vec![0; row_count];
        let kept_count = reduce(boundaries, first_row, row_step, columns, &mut kept);
        let kept_columns = &kept[..kept_count];
        // Recurse on the rows at the odd positions.
        smawk(boundaries, first_row + row_step, 2 * row_step, row_count / 2, kept_columns, argmin);
        interpolate(boundaries, first_row, row_step, row_count, kept_columns, argmin);
    }
}

/// The mean of the values.
#[must_use]
pub fn mean<Number: Scalar>(values: &[Number]) -> Number {
    let mut total = Number::zero();
    let mut index = 0;
    while index < values.len() {
        total = total.plus(values[index]);
        index += 1;
    }
    total.divided_by(Number::from_count(values.len()))
}

/// The boundaries of the values around `center`, with infinity as each cost.
#[must_use]
pub fn value_boundaries<Number: Scalar>(values: &[Number], center: Number) -> Vec<Boundary<Number>> {
    let mut boundaries = Vec::with_capacity(values.len() + 1);
    let mut sum = Number::zero();
    let mut square_sum = Number::zero();
    boundaries.push(Boundary { sum, square_sum, cost: Number::infinity() });
    let mut index = 0;
    while index < values.len() {
        let centered = values[index].minus(center);
        sum = sum.plus(centered);
        square_sum = square_sum.plus(centered.times(centered));
        boundaries.push(Boundary { sum, square_sum, cost: Number::infinity() });
        index += 1;
    }
    boundaries
}

/// The costs of layer 0: one interval that starts at the first value.
#[must_use]
pub fn first_layer<Number: Scalar>(boundaries: &[Boundary<Number>], value_count: usize) -> Vec<Number> {
    let mut costs = Vec::with_capacity(value_count);
    let mut row = 0;
    while row < value_count {
        costs.push(interval_cost(boundaries, 0, row));
        row += 1;
    }
    costs
}

/// Write the cost of each row of a layer into the boundary after the row, for the matrix of the next layer.
pub const fn store_costs<Number: Scalar>(costs: &[Number], boundaries: &mut [Boundary<Number>]) {
    let mut row = 0;
    while row < costs.len() {
        boundaries[row + 1].cost = costs[row];
        row += 1;
    }
}

/// The columns `first .. end`, in order.
#[must_use]
pub fn column_range(first: usize, end: usize) -> Vec<usize> {
    let mut columns = Vec::with_capacity(end - first);
    let mut column = first;
    while column < end {
        columns.push(column);
        column += 1;
    }
    columns
}

/// The costs of one layer, from the matrix of the layer. It writes the chosen column of each row into `choices`.
///
/// The rows before `layer` have no partition into `layer + 1` intervals, so their cost is infinity.
#[must_use]
pub fn next_layer<Number: Scalar>(
    boundaries: &[Boundary<Number>],
    layer: usize,
    value_count: usize,
    choices: &mut [usize],
) -> Vec<Number> {
    let columns = column_range(layer, value_count);
    smawk(boundaries, layer, 1, value_count - layer, &columns, choices);
    let mut costs = Vec::with_capacity(value_count);
    let mut row = 0;
    while row < value_count {
        if row < layer {
            costs.push(Number::infinity());
        } else {
            costs.push(matrix_entry(boundaries, row, choices[row]));
        }
        row += 1;
    }
    costs
}

/// Write the start of each interval, from the last interval to the first.
///
/// `choices` has one row of `value_count` columns for each layer. The chosen column of the last value of an interval is
/// the start of that interval.
pub const fn walk_back(choices: &[usize], value_count: usize, starts: &mut [usize]) {
    let mut last = value_count - 1;
    let mut layer = starts.len() - 1;
    while layer > 0 {
        let first = choices[layer * value_count + last];
        starts[layer] = first;
        last = first - 1;
        layer -= 1;
    }
    starts[0] = 0;
}

/// Partition sorted values into `starts.len()` contiguous intervals with the smallest total squared error.
///
/// It writes the index of the first value of each interval into `starts`, and returns the total squared error.
/// `choices` is the workspace of the walk back, with `starts.len() * sorted_values.len()` entries. The number of
/// intervals is between 1 and the number of values.
#[must_use]
pub fn optimal_starts<Number: Scalar>(sorted_values: &[Number], choices: &mut [usize], starts: &mut [usize]) -> Number {
    let value_count = sorted_values.len();
    let interval_count = starts.len();
    // Center the values on their mean, so that the prefix sums lose fewer digits to cancellation.
    let mut boundaries = value_boundaries(sorted_values, mean(sorted_values));
    let first_costs = first_layer(&boundaries, value_count);
    store_costs(&first_costs, &mut boundaries);
    let mut layer = 1;
    while layer < interval_count {
        let layer_start = layer * value_count;
        let layer_choices = &mut choices[layer_start..layer_start + value_count];
        let costs = next_layer(&boundaries, layer, value_count, layer_choices);
        store_costs(&costs, &mut boundaries);
        layer += 1;
    }
    walk_back(choices, value_count, starts);
    boundaries[value_count].cost
}

#[cfg(test)]
mod tests {
    use super::{optimal_starts, smawk, store_costs, value_boundaries};

    /// Runs the kernel with a workspace of the right size.
    fn partition(sorted_values: &[f64], interval_count: usize) -> (f64, Vec<usize>) {
        let mut choices = vec![0; interval_count * sorted_values.len()];
        let mut starts = vec![0; interval_count];
        let cost = optimal_starts(sorted_values, &mut choices, &mut starts);
        (cost, starts)
    }

    #[test]
    fn two_groups_are_separated() {
        let (cost, starts) = partition(&[1.0, 2.0, 10.0, 11.0], 2);
        assert_eq!(starts, [0, 2]);
        assert!((cost - 1.0).abs() < 1e-12);
    }

    #[test]
    fn one_interval_holds_every_value() {
        let (cost, starts) = partition(&[0.0, 3.0, 6.0], 1);
        assert_eq!(starts, [0]);
        assert!((cost - 18.0).abs() < 1e-12);
    }

    #[test]
    fn one_interval_for_each_value_costs_nothing() {
        let (cost, starts) = partition(&[1.0, 4.0, 9.0], 3);
        assert_eq!(starts, [0, 1, 2]);
        assert!(cost.abs() < 1e-12);
    }

    #[test]
    fn costs_that_are_not_a_number_do_not_stop_the_kernel() {
        // The squares overflow, so each cost is infinite or NaN. Then no order holds, and each index must still fit.
        let (_, starts) = partition(&[-1e200, -1e180, 0.0, 1e180, 1e200], 4);
        assert_eq!(starts[0], 0);
    }

    #[test]
    fn smawk_finds_the_leftmost_column_of_equal_entries() {
        // Equal values make each entry of the matrix zero, so the first column is the leftmost minimum of each row.
        let mut boundaries = value_boundaries(&[0.0; 6], 0.0);
        store_costs(&[0.0; 6], &mut boundaries);
        let mut argmin = vec![9; 6];
        smawk(&boundaries, 1, 1, 5, &[1, 2, 3, 4, 5], &mut argmin);
        assert_eq!(argmin, [9, 1, 1, 1, 1, 1]);
    }
}
