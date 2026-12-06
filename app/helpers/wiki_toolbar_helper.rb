# frozen_string_literal: true

# Redmine - project management software
# Copyright (C) 2006-  Jean-Philippe Lang
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, write to the Free Software
# Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.

module WikiToolbarHelper
  # Returns a textarea with the wiki toolbar
  #
  # Options:
  # * :preview_url - URL used to preview the text (default: preview_text_path)
  # * any other option is passed to textarea_tag
  def wiki_textarea_tag(name, content = nil, options = {})
    options = options.dup
    preview_url = options.delete(:preview_url) || preview_text_path
    options = wiki_textarea_options(options)
    wiki_toolbar(options[:id] || sanitize_to_id(name), preview_url: preview_url) do
      textarea_tag(name, content, options)
    end
  end

  # Renders the wiki toolbar around the textarea returned by the block. The
  # toolbar provides the formatter's editing behaviors; with toolbar: false,
  # only those behaviors and keyboard shortcuts are enabled, without buttons,
  # menus or preview. The textarea must be rendered with the options returned
  # by #wiki_textarea_options.
  def wiki_toolbar(field_id, preview_url: preview_text_path, toolbar: true, &)
    field = capture(&)
    unless Redmine::WikiToolbar.buttons(Setting.text_formatting)
      return field unless toolbar

      # Text formatters that don't use the toolbar can provide their own editor
      helper = Redmine::WikiFormatting.helper_for(Setting.text_formatting)
      editor =
        if helper.method_defined?(:wikitoolbar_for) &&
           ![Redmine::WikiToolbar::Helper, Redmine::WikiFormatting::NullFormatter::Helper].include?(
             helper.instance_method(:wikitoolbar_for).owner
           )
          wikitoolbar_for(field_id, preview_url)
        end
      return safe_join([field, editor].compact)
    end

    heads_for_wiki_formatter if toolbar
    render(partial: 'wiki_toolbar/toolbar',
           locals: {field_id: field_id, field: field, preview_url: preview_url, toolbar: toolbar})
  end

  # Returns the data attributes of a toolbar button
  def wiki_toolbar_button_data(name)
    data =
      if Redmine::WikiToolbar.menus.include?(name)
        {action: 'wiki-toolbar#toggleMenu', wiki_toolbar_menu_param: name}
      elsif name == 'help'
        {action: 'wiki-toolbar#help'}
      else
        {action: 'wiki-toolbar#apply', wiki_toolbar_button_param: name}
      end
    shortcut = Redmine::WikiToolbar.shortcut_for(name)
    data[:wiki_toolbar_shortcut] = shortcut if shortcut
    data
  end

  # Returns the SVG sprite icon for the given toolbar button, or nil if none
  def wiki_toolbar_button_icon(name)
    return unless Redmine::WikiToolbar::LABELS.key?(name) && name != 'pre'

    sprite_icon("wiki-toolbar-#{name}", size: 16)
  end

  # Adds the CSS class and the data attributes used by the wiki textareas
  def wiki_textarea_options(options = {})
    data = (options[:data] || {}).dup
    data[:wiki_toolbar_target] ||= 'field' if Redmine::WikiToolbar.buttons(Setting.text_formatting)
    merged = options.merge(
      class: ['wiki-edit', options[:class]].compact.join(' ').split.uniq.join(' ')
    )
    data.empty? ? merged.except(:data) : merged.merge(data: data)
  end
end
