class ListPagination
  attr_reader :current_page, :total_pages, :total_count, :per_page

  def initialize(page:, total_count:, per_page:)
    @total_count = total_count
    @per_page = per_page
    @total_pages = [ (total_count.to_f / per_page).ceil, 1 ].max
    @current_page = [ [ page.to_s.to_i, 1 ].max, total_pages ].min
  end

  def offset
    (current_page - 1) * per_page
  end

  def first_item
    total_count.zero? ? 0 : offset + 1
  end

  def last_item
    [ offset + per_page, total_count ].min
  end
end
