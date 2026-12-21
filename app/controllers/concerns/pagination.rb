module Pagination
  DEFAULT_PAGE = 1
  DEFAULT_PER_PAGE = 20
  MAX_PER_PAGE = 100

  private

  # Returns the records of the requested page and the `meta` of the response.
  def paginate(scope)
    page = positive_integer_param(:page) || DEFAULT_PAGE
    per_page = [ positive_integer_param(:per_page) || DEFAULT_PER_PAGE, MAX_PER_PAGE ].min
    total = scope.count
    offset = (page - 1) * per_page

    # Skipping the query past the end also avoids an offset too large for PostgreSQL.
    records = offset < total ? scope.offset(offset).limit(per_page) : scope.none

    [ records, { page: page, per_page: per_page, total: total } ]
  end

  def positive_integer_param(name)
    value = params[name].to_s
    value.to_i if value.match?(/\A0*[1-9][0-9]*\z/)
  end
end
