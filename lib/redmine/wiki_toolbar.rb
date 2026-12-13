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

module Redmine
  # Wiki toolbar rendered by app/views/wiki_toolbar and handled by the
  # wiki-toolbar Stimulus controller.
  #
  # A text formatter displays the toolbar by defining WIKI_TOOLBAR_BUTTONS, the
  # groups of buttons, in its helper module. What each button inserts in the
  # text is defined in app/javascript/wiki_formatting/<syntax>.js, where
  # <syntax> defaults to the formatter name and can be overridden via
  # WIKI_TOOLBAR_SYNTAX (e.g. so custom formatters including a core helper
  # inherit its JavaScript syntax module).
  module WikiToolbar
    LABELS = {
      'strong' => :label_wiki_toolbar_strong,
      'em' => :label_wiki_toolbar_italic,
      'ins' => :label_wiki_toolbar_underline,
      'del' => :label_wiki_toolbar_deleted,
      'code' => :label_wiki_toolbar_code,
      'h1' => :label_wiki_toolbar_heading_1,
      'h2' => :label_wiki_toolbar_heading_2,
      'h3' => :label_wiki_toolbar_heading_3,
      'ul' => :label_wiki_toolbar_unordered_list,
      'ol' => :label_wiki_toolbar_ordered_list,
      'tl' => :label_wiki_toolbar_task_list,
      'bq' => :label_wiki_toolbar_quote,
      'unbq' => :label_wiki_toolbar_unquote,
      'table' => :label_wiki_toolbar_table,
      'pre' => :label_wiki_toolbar_preformatted_text,
      'precode' => :label_wiki_toolbar_preformatted_code,
      'link' => :label_wiki_toolbar_wiki_link,
      'img' => :label_wiki_toolbar_image,
      'macro' => :label_wiki_toolbar_macro,
      'help' => :label_wiki_toolbar_help
    }.freeze

    SHORTCUTS = {'strong' => 'b', 'em' => 'i', 'ins' => 'u'}.freeze
    MENUS = %w[table precode macro].freeze
    TABLE_MENU_ROWS = 5
    TABLE_MENU_COLS = 10
    EXCLUDED_MACROS = %i[hello_world].freeze
    MACRO_ARGS = {
      :child_pages => 'page, depth=2, parent=1',
      :collapse => 'title',
      :include => 'page',
      :issue => 'id, project=true, tracker=false, subject=false',
      :macro_list => nil,
      :recent_pages => 'days=7, limit=5, time=true, project=id, include_subprojects=true',
      :thumbnail => 'filename, size=200, title=...'
    }.freeze

    # Returns the groups of buttons of the given text formatter, or nil if it
    # does not use the toolbar
    def self.buttons(format)
      helper = Redmine::WikiFormatting.helper_for(format)
      helper_const(helper, :WIKI_TOOLBAR_BUTTONS)
    end

    # Returns the JavaScript syntax module name for the given text formatter
    def self.syntax_for(format)
      helper = Redmine::WikiFormatting.helper_for(format)
      helper_const(helper, :WIKI_TOOLBAR_SYNTAX) || format.to_s
    end

    # Returns the names of the buttons that open a dropdown menu
    def self.menus
      MENUS
    end

    # Returns metadata for the wiki macros shown in the toolbar macro menu
    def self.macros
      Redmine::WikiFormatting::Macros.available_macros.
        except(*EXCLUDED_MACROS).
        sort_by {|name, _| name.to_s}.
        map do |name, options|
          description = options[:desc].to_s.strip
          summary = description.lines.first.to_s.strip.sub(/\.\s.*/, '.')
          method_name = "macro_#{name}"
          block =
            Redmine::WikiFormatting::Macros::Definitions.method_defined?(method_name) &&
            Redmine::WikiFormatting::Macros::Definitions.instance_method(method_name).arity == 3
          has_args = !MACRO_ARGS.key?(name) || !MACRO_ARGS[name].nil?

          {
            name: name.to_s,
            args: MACRO_ARGS[name],
            has_args: has_args,
            block: block,
            summary: summary,
            description: description
          }
        end
    end

    # Returns the I18n key for the given button name
    def self.label_for(name)
      LABELS.fetch(name) {:"label_wiki_toolbar_#{name}"}
    end

    # Returns the keyboard shortcut key for the given button name, if any
    def self.shortcut_for(name)
      SHORTCUTS[name]
    end

    # Returns a Hash mapping shortcut key => button name for the given text formatter
    def self.shortcuts_for(format)
      buttons(format).to_a.flatten.each_with_object({}) do |name, map|
        shortcut = shortcut_for(name)
        map[shortcut] = name if shortcut
      end
    end

    def self.helper_const(helper, const_name)
      owner = helper.ancestors.take_while {|mod| mod != Object}.find {|mod| mod.const_defined?(const_name, false)}
      owner&.const_get(const_name, false)
    end
    private_class_method :helper_const

    # Helper methods of the text formatters that use the toolbar
    module Helper
      # Renders the toolbar for an existing textarea, which is moved into the
      # toolbar in the browser.
      #
      # Deprecated: use LabelledFormBuilder#wiki_textarea or
      # WikiToolbarHelper#wiki_textarea_tag to render the textarea with its
      # toolbar.
      def wikitoolbar_for(field_id, preview_url = preview_text_path)
        Rails.application.deprecators[:redmine].warn(
          'wikitoolbar_for is deprecated and will be removed in Redmine 8.0. ' \
          'Please use LabelledFormBuilder#wiki_textarea or wiki_textarea_tag instead.'
        )
        return unless Redmine::WikiToolbar.buttons(Setting.text_formatting)

        heads_for_wiki_formatter
        render(partial: 'wiki_toolbar/toolbar',
               locals: {field_id: field_id, field: nil, preview_url: preview_url, adopt_field: true})
      end

      def heads_for_wiki_formatter
        return if @heads_for_wiki_formatter_included

        content_for :header_tags do
          javascript_tag("var wikiImageMimeTypes = #{Redmine::MimeType.by_type('image').to_json};")
        end
        @heads_for_wiki_formatter_included = true
      end
    end
  end
end
