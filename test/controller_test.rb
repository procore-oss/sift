require "test_helper"

class PostsControllerTest < ActionDispatch::IntegrationTest
  test "it works" do
    post = Post.create!

    get("/posts")

    json = JSON.parse(@response.body)
    assert_equal 1, json.size
    assert_equal(post.id, json.first["id"])
  end

  test "it filters on id by value" do
    post = Post.create!
    Post.create!

    get("/posts", params: { filters: { id: post.id } })

    json = JSON.parse(@response.body)
    assert_equal 1, json.size
    assert_equal post.id, json.first["id"]
  end

  test "it filters on id by value for a JSON string array" do
    post1 = Post.create!
    post2 = Post.create!
    _post3 = Post.create!

    get("/posts", params: { filters: { id: "[#{post1.id},#{post2.id}]" } })

    json = JSON.parse(@response.body)
    assert_equal 2, json.size
    ids_array = json.map { |json_hash| json_hash["id"] }
    assert_equal [post1.id, post2.id], ids_array
  end

  test "it fails validation for a JSON string array included with other integers" do
    post1 = Post.create!
    post2 = Post.create!
    post3 = Post.create!

    get("/posts", params: { filters: { id: [post3.id, "[#{post1.id},#{post2.id}]"] } })

    assert_equal "400", @response.code
    json = JSON.parse(@response.body)
    assert_equal json, "errors" => { "id" => ["must be integer, array of integers, or range"] }
  end

  test "it filters on JSON string in combination with other filters to return values that meet all conditions" do
    post1 = Post.create!(rating: 1.25)
    post2 = Post.create!(rating: 1.75)

    get("/posts", params: { filters: { id: "[#{post1.id},#{post2.id}]", rating: post1.rating } })

    json = JSON.parse(@response.body)
    assert_equal json.map { |post| post["id"] }, [post1.id]
  end

  test "it filters on decimals" do
    post = Post.create!(rating: 4.75)
    Post.create!

    get("/posts", params: { filters: { rating: post.rating } })

    json = JSON.parse(@response.body)
    assert_equal 1, json.size
    assert_equal post.id, json.first["id"]
  end

  test "it filters on booleans" do
    post = Post.create!(visible: true)
    Post.create!

    get("/posts", params: { filters: { visible: "1" } })

    json = JSON.parse(@response.body)
    assert_equal 1, json.size
    assert_equal post.id, json.first["id"]
  end

  test "it filters on booleans false" do
    post = Post.create!(visible: false)
    Post.create!

    get("/posts", params: { filters: { visible: "0" } })

    json = JSON.parse(@response.body)
    assert_equal 1, json.size
    assert_equal post.id, json.first["id"]
  end

  test "it invalidates id" do
    Post.create!(visible: false)
    Post.create!
    expected_json = { "errors" => { "id" => ["must be integer, array of integers, or range"] } }

    get("/posts", params: { filters: { id: "poopie" } })

    json = JSON.parse(@response.body)

    assert_equal expected_json, json
  end

  test "it filters on id with a range" do
    post1 = Post.create!
    post2 = Post.create!
    Post.create!
    get("/posts", params: { filters: { id: "#{post1.id}...#{post2.id}" } })

    json = JSON.parse(@response.body)
    assert_equal 2, json.size
  end

  test "it filters on id with an array" do
    post1 = Post.create!
    post2 = Post.create!
    Post.create!
    get("/posts", params: { filters: { id: [post1.id, post2.id] } })

    json = JSON.parse(@response.body)
    assert_equal 2, json.size
  end

  test "it filters on named scope" do
    Post.create!(expiration: 3.days.ago)
    Post.create!(expiration: 1.days.ago)
    get("/posts", params: { filters: { expired_before: 2.days.ago } })

    json = JSON.parse(@response.body)
    assert_equal 1, json.size
  end

  test "it can filter on a scope with multiple values" do
    Post.create!(body: "hi")
    Post.create!(body: "hello")
    Post.create!(body: "hola")
    get("/posts", params: { filters: { body2: ["hi", "hello"] } })

    json = JSON.parse(@response.body)
    assert_equal 2, json.size
  end

  test "the param can have a different name from the internal name" do
    post = Post.create!(title: "hi")
    Post.create!(title: "friend")
    get("/posts", params: { filters: { french_bread: post.title } })

    json = JSON.parse(@response.body)
    assert_equal 1, json.size
  end

  test "it sorts" do
    Post.create!(title: "z")
    Post.create!(title: "a")

    get("/posts", params: { sort: "title" })

    json = JSON.parse(@response.body, object_class: OpenStruct)
    assert_equal ["a", "z"], json.map(&:title)
  end

  test "it sorts descending" do
    Post.create!(title: "z")
    Post.create!(title: "a")

    get("/posts", params: { sort: "-title" })

    json = JSON.parse(@response.body, object_class: OpenStruct)
    assert_equal ["z", "a"], json.map(&:title)
  end

  test "it can do multiple sorts" do
    Post.create!(title: "z")
    Post.create!(title: "g", priority: 1)
    Post.create!(title: "g", priority: 10)
    Post.create!(title: "a")

    get("/posts", params: { sort: "-title,-priority" })

    json = JSON.parse(@response.body, object_class: OpenStruct)
    assert_equal ["z", "g", "g", "a"], json.map(&:title)
    assert_equal [nil, 10, 1, nil], json.map(&:priority)
  end

  test "it errors on unknown fields" do
    expected_json = { "errors" => { "sort" => ["is not included in the list"] } }

    get("/posts", params: { sort: "-not-there" })

    json = JSON.parse(@response.body)
    assert_equal expected_json, json
  end

  test "it custom filters" do
    post = Post.create!
    Post.create!

    get("/posts", params: { filters: { id_array: [post.id] } })
    json = JSON.parse(@response.body)
    assert_equal 1, json.size
    assert_equal post.id, json.first["id"]
  end

  test "it respects custom validation logic" do
    expected_json = { "errors" => { "id_array" => ["Not all values were valid integers"] } }
    post = Post.create!
    Post.create!

    get("/posts", params: { filters: { id_array: [post.id, "zebra"] } })
    json = JSON.parse(@response.body)
    assert_equal json, expected_json
  end

  test "it sorts on string keys" do
    Post.create!(title: "a")
    Post.create!(title: "b")
    Post.create!(title: "z")
    get("/posts", params: { "sort" => "-title" })
    json = JSON.parse(@response.body, object_class: OpenStruct)
    assert_equal ["z", "b", "a"], json.map(&:title)
  end

  test "it sorts on symbol keys" do
    Post.create!(title: "a")
    Post.create!(title: "b")
    Post.create!(title: "z")
    get("/posts", params: { sort: "-title" })
    json = JSON.parse(@response.body, object_class: OpenStruct)
    assert_equal ["z", "b", "a"], json.map(&:title)
  end

  test "it sorts case-insensitively on text/string types" do
    Post.create(title: "b")
    Post.create(title: "A")
    Post.create(title: "C")
    Post.create(title: "d")
    get("/posts", params: { sort: "title" })
    json = JSON.parse(@response.body, object_class: OpenStruct)
    assert_equal ["A", "b", "C", "d"], json.map(&:title)
  end

  test "it respects internal name for non-scope sorts" do
    Post.create(title: "b")
    Post.create(title: "A")
    Post.create(title: "C")
    Post.create(title: "d")
    get("/posts", params: { sort: "foobar" })
    json = JSON.parse(@response.body, object_class: OpenStruct)
    assert_equal ["A", "b", "C", "d"], json.map(&:title)
  end

  test "it sorts with dependent params" do
    Post.create!(body: "b", expiration: "2017-11-11")
    Post.create!(body: "A", expiration: "2017-10-10")
    Post.create!(body: "C", expiration: "2090-08-08")

    get("/posts", params: { sort: "dynamic_sort", date: "2017-12-12" })
    json = JSON.parse(@response.body)

    assert_equal ["A", "b"], (json.map { |post| post.fetch("body") })
  end

  test "it filters with dependent params" do
    Post.create!(priority: 7, expiration: "2017-11-11")
    Post.create!(priority: 5, expiration: "2017-10-10")

    get("/posts", params: { filters: { expired_before_and_priority: "2017-12-12" }, priority: 5 })
    json = JSON.parse(@response.body)

    assert_equal [5], (json.map { |post| post.fetch("priority") })
  end

  test "it sorts by datetime range" do
    base_date = Date.new(2018, 1, 1)
    post1 = Post.create(published_at: base_date)
    Post.create(published_at: (base_date + 3.days))
    date_time_range_string = "2017-12-31T00:00:00+00:00...2018-01-02T00:00:00+00:00"

    get("/posts", params: { filters: { published_at: date_time_range_string } })

    json = JSON.parse(@response.body)
    assert_equal [post1.id], (json.map { |post| post.fetch("id") })
  end

  test "it filters on metadata by jsonb key-value" do
    post = Post.create!(metadata: { 'a' => 4 }.to_json)
    Post.create!(metadata: { 'b' => 5 }.to_json)

    # Stubs are needed because the dummy app DB is not PostgreSQL
    instance_mock = Minitest::Mock.new
    instance_mock.expect :call, Post.where(id: post.id), [Post.all, Hash, ActionController::Parameters, Array]

    class_mock = Minitest::Mock.new
    class_mock.expect :call, instance_mock, [Sift::Parameter]

    Sift::WhereHandler.stub :new, class_mock, [Sift::Parameter] do
      get("/posts", params: { filters: { metadata: { 'a' => 4 }.to_json } })

      json = JSON.parse(@response.body)
      assert_equal 1, json.size
      assert_equal post.id, json.first["id"]
    end

    assert_mock class_mock
    assert_mock instance_mock
  end

  test "it parses a jsonb range value into a hash with a per-key range and not a top-level range" do
    # Regression test for issue #80: a jsonb value that contains a "..." range
    # used to be parsed as a top-level Range by ValueParser before reaching the
    # handler. The outer value must stay a Hash; only the individual key value
    # is turned into a Range (with normalized DateTime endpoints).
    post = Post.create!(metadata: { "published_at" => "2018-01-01" }.to_json)
    Post.create!(metadata: { "published_at" => "2018-02-01" }.to_json)

    start_date = "2018-01-01"
    end_date   = "2018-01-02"
    captured_value = nil

    instance_mock = Minitest::Mock.new
    instance_mock.expect(:call, Post.where(id: post.id)) do |_collection, value, _params, _scope_params|
      captured_value = value
      true
    end

    class_mock = Minitest::Mock.new
    class_mock.expect :call, instance_mock, [Sift::Parameter]

    Sift::WhereHandler.stub :new, class_mock, [Sift::Parameter] do
      get("/posts", params: { filters: { metadata: { published_at: "#{start_date}...#{end_date}" }.to_json } })

      json = JSON.parse(@response.body)
      assert_equal 1, json.size
      assert_equal post.id, json.first["id"]
    end

    refute_instance_of Range, captured_value
    assert_instance_of Hash, captured_value
    range = captured_value.fetch("published_at")
    assert_instance_of Range, range
    assert_equal DateTime.parse(start_date), range.first
    assert_equal DateTime.parse(end_date), range.last
    assert_mock class_mock
    assert_mock instance_mock
  end

  test "it filters on metadata by jsonb array" do
    post = Post.create!(metadata: [1,2,3].to_json)
    Post.create!(metadata: [4,5,6].to_json)

    # Stubs are needed because the dummy app DB is not PostgreSQL
    instance_mock = Minitest::Mock.new
    instance_mock.expect :call, Post.where(id: post.id), [Post.all, Array, ActionController::Parameters, Array]

    class_mock = Minitest::Mock.new
    class_mock.expect :call, instance_mock, [Sift::Parameter]

    Sift::WhereHandler.stub :new, class_mock, [Sift::Parameter] do
      get("/posts", params: { filters: { metadata: [1,2].to_json } })

      json = JSON.parse(@response.body)
      assert_equal 1, json.size
      assert_equal post.id, json.first["id"]
    end

    assert_mock class_mock
    assert_mock instance_mock
  end

  test "it filters with null token on an allow_nil integer column" do
    post_with_nil = Post.create!(priority: nil)
    Post.create!(priority: 5)

    get("/posts", params: { filters: { nullable_priority: "null" } })

    json = JSON.parse(@response.body)
    assert_equal 1, json.size
    assert_equal post_with_nil.id, json.first["id"]
  end

  test "it filters with uppercase NULL token on an allow_nil integer column" do
    post_with_nil = Post.create!(priority: nil)
    Post.create!(priority: 5)

    get("/posts", params: { filters: { nullable_priority: "NULL" } })

    json = JSON.parse(@response.body)
    assert_equal 1, json.size
    assert_equal post_with_nil.id, json.first["id"]
  end

  test "it filters with null token combined with real values on an allow_nil integer column" do
    post_with_nil = Post.create!(priority: nil)
    post_with_five = Post.create!(priority: 5)
    Post.create!(priority: 10)

    get("/posts", params: { filters: { nullable_priority: ["null", post_with_five.priority] } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }.sort
    assert_equal [post_with_nil.id, post_with_five.id].sort, returned_ids
  end

  test "it filters with a JSON null element combined with real values on an allow_nil integer column" do
    post_with_nil = Post.create!(priority: nil)
    post_with_five = Post.create!(priority: 5)
    Post.create!(priority: 10)

    get("/posts", params: { filters: { nullable_priority: "[null,\"5\"]" } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }.sort
    assert_equal [post_with_nil.id, post_with_five.id].sort, returned_ids
  end

  test "it filters with only a JSON null element on an allow_nil integer column" do
    post_with_nil = Post.create!(priority: nil)
    Post.create!(priority: 5)

    get("/posts", params: { filters: { nullable_priority: "[null]" } })

    json = JSON.parse(@response.body)
    assert_equal 1, json.size
    assert_equal post_with_nil.id, json.first["id"]
  end

  test "it rejects a JSON null element on an integer column without allow_nil" do
    get("/posts", params: { filters: { priority: "[null,\"5\"]" } })

    assert_equal "400", @response.code
  end

  test "it rejects an empty string element on an allow_nil integer column" do
    get("/posts", params: { filters: { nullable_priority: ["", "5"] } })

    assert_equal "400", @response.code
  end

  test "it does not treat blank values as null on an allow_nil integer column" do
    Post.create!(priority: nil)
    Post.create!(priority: 5)

    ["", [], "[]"].each do |blank|
      get("/posts", params: { filters: { nullable_priority: blank } })

      assert_equal "400", @response.code, "expected #{blank.inspect} to be rejected, not filtered as IS NULL"
    end
  end

  test "it filters with null token on an allow_nil string column" do
    Post.create!(title: "hello")
    post_with_nil = Post.create!(title: nil)

    get("/posts", params: { filters: { nullable_title: "null" } })

    json = JSON.parse(@response.body)
    assert_equal 1, json.size
    assert_equal post_with_nil.id, json.first["id"]
  end

  test "it rejects null token on an integer column without allow_nil" do
    Post.create!(priority: nil)

    get("/posts", params: { filters: { priority: "null" } })

    assert_equal "400", @response.code
    json = JSON.parse(@response.body)
    assert_equal({ "errors" => { "priority" => ["must be integer, array of integers, or range"] } }, json)
  end

  test "it filters without null token preserves original behavior" do
    post = Post.create!(priority: 5)
    Post.create!(priority: 10)

    get("/posts", params: { filters: { priority: post.priority } })

    json = JSON.parse(@response.body)
    assert_equal 1, json.size
    assert_equal post.id, json.first["id"]
  end

  test "it excludes a single record with negate: true on int" do
    post1 = Post.create!
    post2 = Post.create!

    get("/posts", params: { filters: { exclude_id: post1.id } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [post2.id], returned_ids
  end

  test "it excludes multiple records by array with negate: true on int" do
    post1 = Post.create!
    post2 = Post.create!
    post3 = Post.create!

    get("/posts", params: { filters: { exclude_id: [post1.id, post2.id] } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [post3.id], returned_ids
  end

  test "it excludes multiple records by JSON string array with negate: true on int" do
    post1 = Post.create!
    post2 = Post.create!
    post3 = Post.create!

    get("/posts", params: { filters: { exclude_id: "[#{post1.id},#{post2.id}]" } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [post3.id], returned_ids
  end

  test "it combines filters[id] with negated filters[exclude_id]" do
    post1 = Post.create!
    post2 = Post.create!
    _post3 = Post.create!

    get("/posts", params: { filters: { id: [post1.id, post2.id], exclude_id: post1.id } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [post2.id], returned_ids
  end

  test "it excludes an integer range with negate: true" do
    post1 = Post.create!
    post2 = Post.create!
    post3 = Post.create!

    get("/posts", params: { filters: { exclude_id: "#{post1.id}...#{post2.id}" } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [post3.id], returned_ids
  end

  test "it validates negated int filters the same as positive int filters" do
    get("/posts", params: { filters: { exclude_id: "invalid" } })

    assert_equal "400", @response.code
    json = JSON.parse(@response.body)
    assert_equal({ "errors" => { "exclude_id" => ["must be integer, array of integers, or range"] } }, json)
  end

  test "it excludes matching strings with negate: true" do
    Post.create!(title: "hello")
    other = Post.create!(title: "world")

    get("/posts", params: { filters: { exclude_title: "hello" } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [other.id], returned_ids
  end

  test "it excludes null rows when negate: true is combined with allow_nil: true" do
    Post.create!(priority: nil)
    post_with_five = Post.create!(priority: 5)

    get("/posts", params: { filters: { exclude_nullable_priority: "null" } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [post_with_five.id], returned_ids
  end

  test "it excludes null rows and real values when negate: true is combined with allow_nil: true" do
    Post.create!(priority: nil)
    Post.create!(priority: 5)
    post_with_ten = Post.create!(priority: 10)

    get("/posts", params: { filters: { exclude_nullable_priority: ["null", 5] } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [post_with_ten.id], returned_ids
  end

  test "it excludes JSON null element and real values when negate: true is combined with allow_nil: true" do
    Post.create!(priority: nil)
    Post.create!(priority: 5)
    post_with_ten = Post.create!(priority: 10)

    get("/posts", params: { filters: { exclude_nullable_priority: "[null,\"5\"]" } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [post_with_ten.id], returned_ids
  end

  test "it keeps null rows when negate: true is combined with allow_nil: true and only non-null values are excluded" do
    post_with_nil = Post.create!(priority: nil)
    Post.create!(priority: 5)
    post_with_ten = Post.create!(priority: 10)

    get("/posts", params: { filters: { exclude_nullable_priority: 5 } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }.sort
    assert_equal [post_with_nil.id, post_with_ten.id].sort, returned_ids
  end

  test "it combines negated allow_nil filter with another filter without leaking outer rows" do
    visible_nil = Post.create!(visible: true, priority: nil)
    Post.create!(visible: true, priority: 5)
    visible_ten = Post.create!(visible: true, priority: 10)
    Post.create!(visible: false, priority: nil)

    get("/posts", params: { filters: { visible: "1", exclude_nullable_priority: 5 } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }.sort
    assert_equal [visible_nil.id, visible_ten.id].sort, returned_ids
  end

  test "it handles a large range on a negated allow_nil int filter without expanding it" do
    post_with_nil = Post.create!(priority: nil)
    Post.create!(priority: 5)

    get("/posts", params: { filters: { exclude_nullable_priority: "1...999999999" } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [post_with_nil.id], returned_ids
  end

  test "it rejects blank and malformed inputs on negated int filters" do
    ["", [], "[]", ["", "5"], "-1"].each do |invalid|
      get("/posts", params: { filters: { exclude_id: invalid } })

      assert_equal "400", @response.code, "expected #{invalid.inspect} to return 400"
      json = JSON.parse(@response.body)
      assert_equal({ "errors" => { "exclude_id" => ["must be integer, array of integers, or range"] } }, json)
    end
  end

  test "it excludes multiple strings by array with negate: true" do
    Post.create!(title: "hello")
    Post.create!(title: "world")
    kept = Post.create!(title: "keep")

    get("/posts", params: { filters: { exclude_title: ["hello", "world"] } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [kept.id], returned_ids
  end

  test "it excludes boolean true and false with negate: true" do
    visible_post = Post.create!(visible: true)
    hidden_post = Post.create!(visible: false)

    get("/posts", params: { filters: { exclude_visible: "0" } })
    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [visible_post.id], returned_ids

    get("/posts", params: { filters: { exclude_visible: "1" } })
    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [hidden_post.id], returned_ids
  end

  test "it excludes a decimal value with negate: true" do
    Post.create!(rating: 1.5)
    kept = Post.create!(rating: 4.5)

    get("/posts", params: { filters: { exclude_rating: "1.5" } })

    assert_equal "200", @response.code
    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [kept.id], returned_ids
  end

  test "it excludes a datetime range with negate: true" do
    Post.create!(published_at: DateTime.parse("2020-01-01T12:00:00Z"))
    kept = Post.create!(published_at: DateTime.parse("2020-01-05T12:00:00Z"))

    get("/posts", params: { filters: { exclude_published_at: "2020-01-01T00:00:00Z...2020-01-02T00:00:00Z" } })

    json = JSON.parse(@response.body)
    returned_ids = json.map { |p| p["id"] }
    assert_equal [kept.id], returned_ids
  end
end
