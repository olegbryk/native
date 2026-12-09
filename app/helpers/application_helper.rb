module ApplicationHelper
  def theme_image_tag(light_source, dark_source, **options)
    light_path = image_path(light_source)
    dark_path = image_path(dark_source)
    data = (options.delete(:data) || {}).merge(
      theme_light_src: light_path,
      theme_dark_src: dark_path
    )

    image_tag(dark_theme? ? dark_path : light_path, **options, data: data)
  end

  private

  def dark_theme?
    cookies[:native_theme] == "dark"
  end
end
