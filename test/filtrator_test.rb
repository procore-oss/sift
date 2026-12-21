require "test_helper"

class FiltratorTest < ActiveSupport::TestCase
  test "it takes a collection, params and (optional) filters" do
    Sift::Filtrator.new(Post.all, { id: 1 }, [])
  end

  test "it filters by all the filters you pass it" do
    post = Post.create!
    filter = Sift::Filter.new(:id, :int, :id, nil)

    collection = Sift::Filtrator.filter(
      Post.all,
      { filters: { id: post.id } },
      [filter],
    )

    assert_equal Post.where(id: post.id), collection
  end

  test "it filters by boolean field even when the value is false" do
    Post.create!(visible: false)
    filter = Sift::Filter.new(:visible, :boolean, :visible, nil)

    collection = Sift::Filtrator.filter(
      Post.all,
      { filters: { visible: false } },
      [filter],
    )

    assert_equal Post.where(visible: false), collection
  end

  test "it does not activate a filter when the value is blank" do
    post = Post.create!(title: "hello")
    filter = Sift::Filter.new(:title, :string, :title, nil)

    # A blank value (nil / "" / []) must leave the filter inactive so the full
    # collection is returned, rather than applying e.g. `WHERE title = ''`
    # (which 500s on non-string columns).
    ["", nil, []].each do |blank|
      collection = Sift::Filtrator.filter(Post.all, { filters: { title: blank } }, [filter])

      assert_equal [post], collection.to_a, "blank value #{blank.inspect} should leave the filter inactive"
    end
  end

  test "it will not try to make a range out of a string field that includes ..." do
    post = Post.create!(title: "wow...man")
    filter = Sift::Filter.new(:title, :string, :title, nil)

    collection = Sift::Filtrator.filter(
      Post.all,
      { filters: { title: post.title } },
      [filter],
    )

    assert_equal Post.where(id: post.id).to_a, collection.to_a
  end

  test "it returns default when filter param not passed" do
    Post.create!(body: "foo")
    Post.create!(body: "bar")
    filter = Sift::Filter.new(:body2, :scope, :body2, ->(c) { c.order(:body) })
    collection = Sift::Filtrator.filter(Post.all, {}, [filter])

    assert_equal [Post.second, Post.first], collection.to_a
  end

  test "it will not return default if param passed" do
    Post.create!(body: "foo")
    filtered_post = Post.create!(body: "bar")
    filter = Sift::Filter.new(:body2, :scope, :body2, nil)
    collection = Sift::Filtrator.filter(
      Post.all,
      { filters: { body2: "bar" } },
      [filter],
    )

    assert_equal Post.where(id: filtered_post.id).to_a, collection.to_a
  end

  test "it can filter on scopes that need values from params" do
    Post.create!(priority: 5, expiration: "2017-01-01")
    Post.create!(priority: 5, expiration: "2017-01-02")
    Post.create!(priority: 7, expiration: "2020-10-20")
    filter = Sift::Filter.new(
      :expired_before_and_priority,
      :scope,
      :expired_before_and_priority,
      nil,
      nil,
      [:priority],
    )
    collection = Sift::Filtrator.filter(
      Post.all,
      { filters: { expired_before_and_priority: "2017-12-31" }, priority: 5 },
      [filter],
    )

    assert_equal 3, Post.count
    assert_equal 2, Post.expired_before_and_priority("2017-12-31", priority: 5).count
    assert_equal 2, collection.count

    assert_equal(
      Post.expired_before_and_priority("2017-12-31", priority: 5).to_a,
      collection.to_a,
    )
  end

  test "it can filter on scopes that need multiple values from params" do
    Post.create!(priority: 5, expiration: "2017-01-01")
    Post.create!(priority: 5, expiration: "2017-01-02")
    Post.create!(priority: 7, expiration: "2020-10-20")

    filter = Sift::Filter.new(
      :ordered_expired_before_and_priority,
      :scope,
      :ordered_expired_before_and_priority,
      nil,
      nil,
      [:date, :priority],
    )
    collection = Sift::Filtrator.filter(
      Post.all,
      {
        filters: { ordered_expired_before_and_priority: "ASC" },
        priority: 5,
        date: "2017-12-31"
      },
      [filter],
    )

    assert_equal 3, Post.count
    assert_equal 2, Post.ordered_expired_before_and_priority("ASC", date: "2017-12-31", priority: 5).count
    assert_equal 2, collection.count

    assert_equal Post.ordered_expired_before_and_priority("ASC", date: "2017-12-31", priority: 5).to_a, collection.to_a
  end

  test "it can sort on scopes that do not require arguments" do
    Post.create!(body: "zzzz")
    Post.create!(body: "aaaa")
    Post.create!(body: "ffff")
    sort = Sift::Sort.new(:body, :scope, :order_on_body_no_params)
    # scopes that take no param seem silly, as the user's designation of sort direction would be rendered useless
    # unless the controller does some sort of parsing on user's input and handles the sort on its own
    # nonetheless, Sift supports it :)
    collection = Sift::Filtrator.filter(Post.all, { sort: "-body" }, [sort])

    assert_equal Post.order_on_body_no_params.to_a, collection.to_a
  end

  test "it can sort on scopes that require one argument" do
    Post.create!(body: "zzzz")
    Post.create!(body: "aaaa")
    Post.create!(body: "ffff")
    sort = Sift::Sort.new(
      :body,
      :scope,
      :order_on_body_one_param,
      [:direction],
    )
    collection = Sift::Filtrator.filter(Post.all, { sort: "-body" }, [sort])

    assert_equal Post.order_on_body_one_param(:desc).to_a, collection.to_a
  end

  test "it can sort on scopes that require multiple arguments" do
    Post.create!(body: "zzzz")
    Post.create!(body: "aaaa")
    Post.create!(body: "ffff")
    sort = Sift::Sort.new(
      :body,
      :scope,
      :order_on_body_multi_param,
      ["aaaa", :direction],
    )
    collection = Sift::Filtrator.filter(Post.all, { sort: "-body" }, [sort])

    assert_equal Post.order_on_body_multi_param("aaaa", :desc).to_a, collection.to_a
  end

  test "it can sort on scopes that are passed a lambda" do
    Post.create!(body: "zzzz")
    Post.create!(body: "aaaa")
    Post.create!(body: "ffff")
    sort = Sift::Sort.new(
      :body,
      :scope,
      :order_on_body_multi_param,
      [lambda { "aaaa" }, :direction],
    )
    collection = Sift::Filtrator.filter(Post.all, { sort: "-body" }, [sort])

    assert_equal Post.order_on_body_multi_param("aaaa", :desc).to_a, collection.to_a
  end

  test "it can sort on scopes that require multiple dynamic arguments" do
    Post.create!(body: "zzzz", expiration: "2017-01-01")
    Post.create!(body: "aaaa", expiration: "2017-01-01")
    Post.create!(body: "ffff", expiration: "2020-10-20")
    sort = Sift::Sort.new(
      :dynamic_sort,
      :scope,
      :expired_before_ordered_by_body,
      [:date, :direction],
    )
    collection = Sift::Filtrator.filter(
      Post.all,
      { date: "2017-12-31", sort: "dynamic_sort", filters: {} },
      [sort],
    )

    assert_equal 3, Post.count
    assert_equal 2, Post.expired_before_ordered_by_body("2017-12-31", :asc).count
    assert Post.expired_before_ordered_by_body("2017-12-31", :asc).first.body == "aaaa"
    assert Post.expired_before_ordered_by_body("2017-12-31", :asc).last.body == "zzzz"

    assert_equal 2, collection.count

    assert collection.first.body == "aaaa"
    assert collection.last.body == "zzzz"

    assert_equal Post.expired_before_ordered_by_body("2017-12-31", :asc).to_a, collection.to_a
  end

  test "it can utilize the tap parameter to mutate a param" do
    Post.create!(priority: 5, expiration: "2017-01-01T00:00:00+00:00")
    Post.create!(priority: 5, expiration: "2017-01-02T00:00:00+00:00")
    Post.create!(priority: 7, expiration: "2020-10-20T00:00:00+00:00")

    filter = Sift::Filter.new(
      :expiration,
      :datetime,
      :expiration,
      nil,
      nil,
      [],
      ->(value, params) {
        if params[:mutate].present?
          "2017-01-02T00:00:00+00:00...2017-01-02T00:00:00+00:00"
        else
          value
        end
      },
    )
    collection = Sift::Filtrator.filter(
      Post.all,
      {
        filters: { expiration: "2017-01-01...2017-01-01" },
        mutate: true
      },
      [filter],
    )

    assert_equal 3, Post.count
    assert_equal 1, collection.count

    assert_equal Post.where(expiration: "2017-01-02").to_a, collection.to_a
  end

  test "it can filter on scopes that need multiple values from params with a tap" do
    Post.create!(priority: 5, expiration: "2017-01-01")
    Post.create!(priority: 5, expiration: "2017-01-02")
    Post.create!(priority: 7, expiration: "2020-10-20")

    filter = Sift::Filter.new(
      :ordered_expired_before_and_priority,
      :scope,
      :ordered_expired_before_and_priority,
      nil,
      nil,
      [:date, :priority],
      ->(_value, _params) {
        "ASC"
      },
    )
    collection = Sift::Filtrator.filter(
      Post.all,
      {
        filters: { ordered_expired_before_and_priority: "DESC" },
        priority: 5,
        date: "2017-12-31"
      },
      [filter],
    )

    assert_equal 3, Post.count
    assert_equal 2, Post.ordered_expired_before_and_priority("ASC", date: "2017-12-31", priority: 5).count
    assert_equal 2, collection.count

    assert_equal Post.ordered_expired_before_and_priority("ASC", date: "2017-12-31", priority: 5).to_a, collection.to_a
  end

  test "it does not activate a negated filter when the value is blank" do
    post = Post.create!(title: "hello")
    filter = Sift::Filter.new(:exclude_id, :int, :id, nil, nil, [], nil, negate: true)

    ["", nil, []].each do |blank|
      collection = Sift::Filtrator.filter(Post.all, { filters: { exclude_id: blank } }, [filter])

      assert_equal [post], collection.to_a, "blank value #{blank.inspect} should leave the negated filter inactive"
    end
  end

  test "it applies tap before negating a filter" do
    post1 = Post.create!(title: "HELLO")
    post2 = Post.create!(title: "WORLD")
    filter = Sift::Filter.new(:exclude_title, :string, :title, nil, nil, [], ->(value, _params) { value.upcase }, negate: true)

    collection = Sift::Filtrator.filter(Post.all, { filters: { exclude_title: "hello" } }, [filter])

    assert_equal [post2], collection.to_a
    refute_includes collection.to_a, post1
  end

  test "it runs default when negated filter param is omitted and negates when provided" do
    post1 = Post.create!(priority: 1)
    post2 = Post.create!(priority: 2)
    filter = Sift::Filter.new(:exclude_priority, :int, :priority, ->(c) { c.where(priority: 1) }, nil, [], nil, negate: true)

    default_collection = Sift::Filtrator.filter(Post.all, {}, [filter])
    filtered_collection = Sift::Filtrator.filter(Post.all, { filters: { exclude_priority: 1 } }, [filter])

    assert_equal [post1], default_collection.to_a
    assert_equal [post2], filtered_collection.to_a
  end
end
