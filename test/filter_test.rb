require "test_helper"

class FilterTest < ActiveSupport::TestCase
  test "it is initialized with the a param and a type" do
    filter = Sift::Filter.new("hi", :int, "hi", nil)

    assert_equal "hi", filter.param
    assert_equal :int, filter.type
    assert_equal "hi", filter.parameter.internal_name
  end

  test "it raises if the type is unknown" do
    assert_raise RuntimeError do
      Sift::Filter.new("hi", :foo, "hi", nil)
    end
  end

  test "it raises an exception if scope_params is not an array" do
    assert_raise ArgumentError do
      Sift::Filter.new("hi", :scope, "hi", nil, nil, {})
    end
  end

  test "it raises an exception if scope_params does not contain symbols" do
    assert_raise ArgumentError do
      Sift::Filter.new("hi", :scope, "hi", nil, nil, ["foo"])
    end
  end

  test "it knows what validation it needs when a datetime" do
    filter = Sift::Filter.new("hi", :datetime, "hi", nil)
    expected_validation = { format: { with: /\A.+(?:[^.]\.\.\.[^.]).+\z/, message: "must be a range" }, valid_date_range: true }

    assert_equal expected_validation, filter.validation(nil)
  end

  test "it knows what validation it needs when an int" do
    filter = Sift::Filter.new("hi", :int, "hi", nil)
    expected_validation = { valid_int: true }

    assert_equal expected_validation, filter.validation(nil)
  end

  test "it accepts a singular int or array of ints" do
    filter = Sift::Filter.new([1, 2], :int, [1, 2], nil)
    expected_validation = { valid_int: true }

    assert_equal expected_validation, filter.validation(nil)
  end

  test "it does not accept a mixed array when the type is int" do
    filter = Sift::Filter.new([1, 2, "a"], :int, [1, 2, "a"], nil)
    expected_validation = { valid_int: true }

    assert_equal expected_validation, filter.validation(nil)
  end

  test "it does not accept an empty array for type int" do
    filter = Sift::Filter.new([], :int, [], nil)
    expected_validation = { valid_int: true }

    assert_equal expected_validation, filter.validation(nil)
  end

  test "it knows what validation it needs when a decimal" do
    filter = Sift::Filter.new("hi", :decimal, "hi", nil)
    expected_validation = { numericality: true, allow_nil: true }

    assert_equal expected_validation, filter.validation(nil)
  end

  test "it knows what validation it needs when a boolean" do
    filter = Sift::Filter.new("hi", :boolean, "hi", nil)
    expected_validation = { inclusion: { in: [true, false] }, allow_nil: true }

    assert_equal expected_validation, filter.validation(nil)
  end

  test "it accepts a tap parameter" do
    filter = Sift::Filter.new("hi", :boolean, "hi", nil, nil, [], ->(_value, _params) {
      false
    })

    assert_equal false, filter.instance_variable_get("@tap").call(true, {})
  end

  test "it defaults negate to false and accepts negate: true for column types" do
    default_filter = Sift::Filter.new(:id, :int, :id, nil)
    negated_filter = Sift::Filter.new(:exclude_id, :int, :id, nil, nil, [], nil, negate: true)

    assert_equal false, default_filter.parameter.negate
    assert_equal true, negated_filter.parameter.negate
  end

  test "it raises ArgumentError when negate is true for scope filters" do
    assert_raise ArgumentError do
      Sift::Filter.new(:without_ids, :scope, :without_ids, nil, nil, [], nil, negate: true)
    end
  end

  test "it raises ArgumentError when negate is true for jsonb filters" do
    assert_raise ArgumentError do
      Sift::Filter.new(:metadata, :jsonb, :metadata, nil, nil, [], nil, negate: true)
    end
  end

  test "it coerces negate: nil to false" do
    filter = Sift::Filter.new(:id, :int, :id, nil, nil, [], nil, negate: nil)

    assert_equal false, filter.parameter.negate
  end

  test "it still raises unknown filter type when negate is true" do
    error = assert_raise RuntimeError do
      Sift::Filter.new(:id, :foo, :id, nil, nil, [], nil, negate: true)
    end

    assert_equal "unknown filter type: foo", error.message
  end

  test "filter_on raises ArgumentError when negate is true for scope or jsonb" do
    assert_raise ArgumentError do
      Class.new do
        include Sift
        filter_on :without_ids, type: :scope, negate: true
      end
    end

    assert_raise ArgumentError do
      Class.new do
        include Sift
        filter_on :metadata, type: :jsonb, negate: true
      end
    end
  end
end
