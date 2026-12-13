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

require_relative '../test_helper'

class WikiToolbarHelperTest < Redmine::HelperTest
  include ApplicationHelper
  include Redmine::I18n
  helper CustomFieldsHelper, SettingsHelper

  def test_wiki_textarea_tag_should_render_the_textarea_inside_the_toolbar
    with_settings :text_formatting => 'common_mark' do
      html = render_erb("<%= wiki_textarea_tag('content[text]', 'Hello', :rows => 5, :preview_url => '/preview', :data => {:auto_complete => true}) %>")

      assert_select_in html, 'div.wiki-toolbar.jstBlock[data-controller=wiki-toolbar]:not([hidden]):not([data-wiki-toolbar-field-id-value])' do
        assert_select '[data-wiki-toolbar-format-value=common_mark]'
        assert_select '[data-wiki-toolbar-preview-url-value=?]', '/preview'
        assert_select '[data-wiki-toolbar-help-url-value=?]', '/help/wiki_syntax'
        assert_select 'div.wiki-toolbar-tabs.jstTabs ul[role=tablist]' do
          assert_select 'a.tab-edit.selected[aria-selected=true]', :text => 'Edit'
          assert_select 'a.tab-preview[aria-selected=false]', :text => 'Preview'
          assert_select 'div.wiki-toolbar-buttons.jstElements'
        end
        assert_select 'div.wiki-toolbar-editor.jstEditor' do
          assert_select 'textarea#content_text.wiki-edit[name=?][rows="5"][data-wiki-toolbar-target=field][data-auto-complete=true]',
                        'content[text]', :text => 'Hello'
          assert_select 'textarea + div.wiki-preview.hidden#preview_content_text[data-wiki-toolbar-target=preview]'
        end
      end
    end
  end

  def test_wiki_textarea_tag_should_render_only_the_textarea_without_text_formatting
    with_settings :text_formatting => '' do
      html = render_erb("<%= wiki_textarea_tag('content[text]', 'Hello') %>")

      assert_select_in html, 'div.jstBlock', 0
      assert_select_in html, 'textarea#content_text.wiki-edit:not([data-wiki-toolbar-target])'
    end
  end

  def test_wiki_textarea_tag_should_not_emit_deprecation_for_helper_including_wiki_toolbar_without_buttons
    helper = Module.new {include Redmine::WikiToolbar::Helper}
    Redmine::WikiFormatting.stubs(:helper_for).returns(helper)

    html = nil
    assert_not_deprecated(Rails.application.deprecators[:redmine]) do
      html = render_erb("<%= wiki_textarea_tag('notes') %>")
    end
    assert_select_in html, 'textarea#notes:not([data-wiki-toolbar-target])'
    assert_select_in html, 'div.jstBlock', 0
  end

  def test_wiki_textarea_tag_should_render_the_editor_of_a_formatter_without_toolbar_buttons
    helper = Module.new do
      def wikitoolbar_for(field_id, preview_url)
        tag.div(:id => "editor-for-#{field_id}")
      end
    end
    Redmine::WikiFormatting.stubs(:helper_for).returns(helper)

    html = render_erb("<%= wiki_textarea_tag('notes') %>")
    assert_select_in html, 'textarea#notes:not([data-wiki-toolbar-target]) + div#editor-for-notes'
    assert_select_in html, 'div.jstBlock', 0
  end

  def test_wiki_toolbar_without_toolbar_should_render_the_textarea_inside_the_editor
    with_settings :text_formatting => 'textile' do
      html = render_erb("<%= wiki_toolbar('notes', toolbar: false) { textarea_tag('notes', '', wiki_textarea_options) } %>")
      assert_select_in html,
                       'div.jstBlock[data-controller=wiki-toolbar][data-action="keydown->wiki-toolbar#shortcut"]' \
                       '[data-wiki-toolbar-format-value=textile][data-wiki-toolbar-shortcuts-value]' \
                       ' div.jstEditor[data-wiki-toolbar-target=editor] textarea#notes[data-wiki-toolbar-target=field]'
      assert_select_in html, '.jstTabs, .wiki-preview, [popover]', 0
    end
  end

  def test_wiki_toolbar_without_toolbar_should_render_only_the_field_for_a_formatter_without_buttons
    helper = Module.new do
      def wikitoolbar_for(field_id, preview_url)
        tag.div(:id => "editor-for-#{field_id}")
      end
    end
    Redmine::WikiFormatting.stubs(:helper_for).returns(helper)

    html = render_erb("<%= wiki_toolbar('notes', toolbar: false) { textarea_tag('notes', '', wiki_textarea_options) } %>")
    assert_select_in html, 'textarea#notes:not([data-wiki-toolbar-target])'
    assert_select_in html, '.jstBlock, #editor-for-notes', 0
  end

  def test_wiki_textarea_tag_should_not_duplicate_the_wiki_edit_class
    with_settings :text_formatting => 'textile' do
      html = render_erb("<%= wiki_textarea_tag('notes', '', :class => 'wiki-edit other') %>")
      assert_select_in html, 'textarea[class=?]', 'wiki-edit other'
    end
  end

  def test_common_mark_buttons
    with_settings :text_formatting => 'common_mark' do
      html = render_erb("<%= wiki_textarea_tag('notes') %>")

      assert_select_in html, 'div.wiki-toolbar-buttons.jstElements' do
        assert_select 'button', 20
        assert_select 'span.wiki-toolbar-spacer.jstSpacer', 5
        assert_select 'button.wiki-toolbar-button-strong.jstb_strong[title=?][data-action=?][data-wiki-toolbar-button-param=strong][data-wiki-toolbar-shortcut=b]:not([aria-haspopup])',
                      'Strong', 'wiki-toolbar#apply' do
          assert_select 'svg.s16.icon-svg[aria-hidden=true] use[href$="#icon--wiki-toolbar-strong"]'
        end
        assert_select 'button.wiki-toolbar-button-ul.jstb_ul svg.s16.icon-svg[aria-hidden=true] use[href$="#icon--list"]'
        assert_select 'button.wiki-toolbar-button-pre.jstb_pre svg', 0
        assert_select 'button.jstb_tl[data-wiki-toolbar-button-param=tl]'
        assert_select 'button.jstb_table[aria-haspopup=true][aria-expanded=false][data-action=?][data-wiki-toolbar-menu-param=table]', 'wiki-toolbar#toggleMenu'
        assert_select 'button.jstb_precode[aria-haspopup=true][aria-expanded=false][data-action=?][data-wiki-toolbar-menu-param=precode]', 'wiki-toolbar#toggleMenu'
        assert_select 'button.wiki-toolbar-button-img + button.wiki-toolbar-button-macro.jstb_macro[aria-haspopup=true][aria-expanded=false][data-action=?][data-wiki-toolbar-menu-param=macro]', 'wiki-toolbar#toggleMenu' do
          assert_select 'svg.s16.icon-svg[aria-hidden=true] use[href$="#icon--wiki-toolbar-macro"]'
        end
        assert_select 'button.jstb_help[data-action=?]', 'wiki-toolbar#help'
      end
    end
  end

  def test_textile_buttons
    with_settings :text_formatting => 'textile' do
      html = render_erb("<%= wiki_textarea_tag('notes') %>")

      assert_select_in html, 'div.jstBlock[data-wiki-toolbar-format-value=textile]'
      assert_select_in html, 'div.jstElements' do
        assert_select 'button', 19
        assert_select 'button.jstb_tl', 0
        assert_select 'button.wiki-toolbar-button-img + button.wiki-toolbar-button-macro[data-wiki-toolbar-menu-param=macro]'
      end
    end
  end

  def test_buttons_of_a_helper_including_a_core_helper
    helper = Module.new {include Redmine::WikiFormatting::CommonMark::Helper}
    Redmine::WikiFormatting.stubs(:helper_for).with('foo').returns(helper)

    assert_equal Redmine::WikiFormatting::CommonMark::Helper::WIKI_TOOLBAR_BUTTONS, Redmine::WikiToolbar.buttons('foo')
    assert_equal 'common_mark', Redmine::WikiToolbar.syntax_for('foo')

    with_settings :text_formatting => 'foo' do
      html = render_erb("<%= wiki_textarea_tag('notes') %>")
      assert_select_in html, 'div.jstBlock[data-wiki-toolbar-format-value=foo][data-wiki-toolbar-syntax-value=common_mark]'
    end
  end

  def test_syntax_for_standalone_helper_and_non_object_constants
    helper = Module.new
    Redmine::WikiFormatting.stubs(:helper_for).with('bar').returns(helper)
    Object.const_set(:WIKI_TOOLBAR_BUTTONS, [%w[strong]])
    Object.const_set(:WIKI_TOOLBAR_SYNTAX, 'leaked')

    assert_nil Redmine::WikiToolbar.buttons('bar')
    assert_equal 'bar', Redmine::WikiToolbar.syntax_for('bar')
  ensure
    Object.send(:remove_const, :WIKI_TOOLBAR_BUTTONS) if Object.const_defined?(:WIKI_TOOLBAR_BUTTONS, false)
    Object.send(:remove_const, :WIKI_TOOLBAR_SYNTAX) if Object.const_defined?(:WIKI_TOOLBAR_SYNTAX, false)
  end

  def test_buttons_should_be_translated
    with_settings :text_formatting => 'common_mark' do
      set_language_if_valid 'fr'
      html = render_erb("<%= wiki_textarea_tag('notes') %>")

      assert_select_in html, 'a.tab-edit', :text => ::I18n.t(:button_edit, :locale => 'fr')
      assert_select_in html, 'button.jstb_strong[title=?]', ::I18n.t(:label_wiki_toolbar_strong, :locale => 'fr')
    end
  end

  def test_actions
    with_settings :text_formatting => 'common_mark' do
      html = render_erb("<%= wiki_textarea_tag('notes') %>")
      actions = Nokogiri::HTML.fragment(html).at_css('div.jstBlock')['data-action'].split

      assert_equal ['keydown->wiki-toolbar#shortcut',
                    'keydown.ctrl+shift+p@window->wiki-toolbar#togglePreview',
                    'keydown.meta+shift+p@window->wiki-toolbar#togglePreview'], actions
    end
  end

  def test_shortcuts_should_map_keys_to_buttons_with_and_without_toolbar
    with_settings :text_formatting => 'common_mark' do
      ['true', 'false'].each do |toolbar|
        html = render_erb("<%= wiki_toolbar('notes', toolbar: #{toolbar}) { textarea_tag('notes', '', wiki_textarea_options) } %>")
        block = Nokogiri::HTML.fragment(html).at_css('.jstBlock')

        assert_equal({'b' => 'strong', 'i' => 'em', 'u' => 'ins'}, JSON.parse(block['data-wiki-toolbar-shortcuts-value']))
        assert_includes block['data-action'].split, 'keydown->wiki-toolbar#shortcut'
      end
    end
  end

  def test_precode_menu_should_list_the_user_languages
    User.current = User.find(2)
    User.current.pref.update!(:toolbar_language_options => 'ruby,python')

    with_settings :text_formatting => 'textile' do
      html = render_erb("<%= wiki_textarea_tag('notes') %>")

      assert_select_in html, 'template[data-wiki-toolbar-menu=precode] ul.wiki-toolbar-menu.jstMenu.dropdown-content[role=menu][popover=auto]' do
        assert_select 'button.dropdown-item[role=menuitem][tabindex="-1"]', 2
      end
      assert_select_in html, 'ul.jstMenu button[data-action=?][data-wiki-toolbar-lang-param=ruby]', 'wiki-toolbar#insertPrecode',
                       :text => 'ruby'
    end
  end

  def test_table_menu
    with_settings :text_formatting => 'common_mark' do
      html = render_erb("<%= wiki_textarea_tag('notes') %>")

      assert_select_in html, 'template[data-wiki-toolbar-menu=table] table.table-generator.dropdown-content[popover=auto]' do
        assert_select 'tr', 5
        assert_select 'td button[tabindex="-1"]', 50
        assert_select 'td button[title=?][data-action=?][data-wiki-toolbar-cols-param="3"][data-wiki-toolbar-rows-param="2"]',
                      '3×2', 'wiki-toolbar#insertTable'
      end
    end
  end

  def test_macro_menu
    with_settings :text_formatting => 'common_mark' do
      html = render_erb("<%= wiki_textarea_tag('notes') %>")

      assert_select_in html, 'template[data-wiki-toolbar-menu=macro] ul.wiki-toolbar-menu.wiki-toolbar-macro-menu.jstMenu.dropdown-content[role=menu][popover=auto]' do
        assert_select 'button[data-wiki-toolbar-name-param=hello_world]', 0
        assert_select 'button.dropdown-item[role=menuitem][tabindex="-1"][data-action=?]' \
                      '[data-wiki-toolbar-name-param=collapse][data-wiki-toolbar-args-param=true][data-wiki-toolbar-block-param=true][title]',
                      'wiki-toolbar#insertMacro' do
          assert_select 'strong.macro-name', :text => 'collapse'
          assert_select 'span.macro-args', :text => '(title)'
          assert_select 'span.macro-description', :text => /collapsed block/
        end
        assert_select 'button.dropdown-item[data-wiki-toolbar-name-param=thumbnail]' \
                      '[data-wiki-toolbar-args-param=true][data-wiki-toolbar-block-param=false]' do
          assert_select 'strong.macro-name', :text => 'thumbnail'
          assert_select 'span.macro-args', :text => '(filename, size=200, title=...)'
        end
        assert_select 'button.dropdown-item[data-wiki-toolbar-name-param=macro_list]' \
                      '[data-wiki-toolbar-args-param=false][data-wiki-toolbar-block-param=false]' do
          assert_select 'strong.macro-name', :text => 'macro_list'
          assert_select 'span.macro-args', 0
        end
      end
    end
  end

  def test_plugin_can_add_custom_button_and_menu
    with_settings :text_formatting => 'common_mark' do
      buttons = Redmine::WikiToolbar.buttons('common_mark') + [%w[custom custom_menu]]
      menus = Redmine::WikiToolbar.menus + %w[custom_menu]

      Redmine::WikiToolbar.stubs(:buttons).returns(buttons)
      Redmine::WikiToolbar.stubs(:menus).returns(menus)

      html = render_erb("<%= wiki_textarea_tag('notes') %>")

      assert_select_in html, 'button.jstb_custom[data-action=?][data-wiki-toolbar-button-param=custom]', 'wiki-toolbar#apply'
      assert_select_in html, 'button.jstb_custom_menu[data-action=?][data-wiki-toolbar-menu-param=custom_menu]', 'wiki-toolbar#toggleMenu'
    end
  end

  def test_wiki_toolbar_should_wrap_the_block
    with_settings :text_formatting => 'common_mark' do
      html = render_erb(<<~ERB)
        <%= wiki_toolbar 'comment_comments', :preview_url => '/preview' do %>
          <%= textarea 'comment', 'comments', wiki_textarea_options(:rows => 3) %>
        <% end %>
      ERB

      assert_select_in html, 'div.jstBlock div.jstEditor textarea#comment_comments[data-wiki-toolbar-target=field]'
      assert_select_in html, 'div.wiki-preview#preview_comment_comments'
    end
  end

  def test_custom_field_form_field_should_wrap_full_text_custom_field_in_a_form_field
    field = ProjectCustomField.create!(:name => 'Long text', :field_format => 'text', :text_formatting => 'full')
    value = CustomFieldValue.new(:custom_field => field, :customized => Project.new)

    with_settings :text_formatting => 'common_mark' do
      html = render_erb("<%= custom_field_form_field(:project, value) %>", :value => value)
      assert_select_in html, 'p', 0
      assert_select_in html, "div.form-field > label[for=project_custom_field_values_#{field.id}] + div.jstBlock" \
                             " textarea#project_custom_field_values_#{field.id}"
    end
  end

  def test_custom_field_form_field_should_wrap_other_custom_field_in_a_paragraph
    field = ProjectCustomField.create!(:name => 'Short text', :field_format => 'string')
    value = CustomFieldValue.new(:custom_field => field, :customized => Project.new)

    html = render_erb("<%= custom_field_form_field(:project, value, :required => true) %>", :value => value)
    assert_select_in html, 'div.form-field', 0
    assert_select_in html, "p > label[for=project_custom_field_values_#{field.id}] span.required"
    assert_select_in html, "p > input#project_custom_field_values_#{field.id}"
  end

  def test_custom_field_tag_with_wiki_toolbar
    field = IssueCustomField.create!(:name => 'Long text', :field_format => 'text', :text_formatting => 'full')
    value = CustomFieldValue.new(:custom_field => field, :customized => Issue.new)

    with_settings :text_formatting => 'common_mark' do
      html = render_erb("<%= custom_field_tag_with_label(:issue, value, :wiki_toolbar => true, :preview_url => '/preview') %>", :value => value)
      assert_select_in html, "label[for=issue_custom_field_values_#{field.id}]"
      assert_select_in html, "div.jstBlock[data-wiki-toolbar-preview-url-value='/preview'] textarea#issue_custom_field_values_#{field.id}.wiki-edit"

      html = render_erb("<%= custom_field_tag_with_label(:issue, value) %>", :value => value)
      assert_select_in html, "label[for=issue_custom_field_values_#{field.id}]"
      # The editing behaviors and shortcuts are enabled by the wiki toolbar without its buttons and preview
      assert_select_in html,
                       'div.jstBlock[data-controller=wiki-toolbar][data-action="keydown->wiki-toolbar#shortcut"]' \
                       '[data-wiki-toolbar-format-value=common_mark][data-wiki-toolbar-shortcuts-value]' do
        assert_select 'div.jstEditor[data-wiki-toolbar-target=editor]' do
          assert_select "textarea#issue_custom_field_values_#{field.id}.wiki-edit[data-auto-complete=true][data-wiki-toolbar-target=field]"
        end
        assert_select '.jstTabs, .jstElements, .wiki-preview, [popover]', 0
      end
    end
  end

  def test_custom_field_tag_with_label_should_preserve_for_with_custom_editor
    field = IssueCustomField.create!(:name => 'Long text', :field_format => 'text', :text_formatting => 'full')
    value = CustomFieldValue.new(:custom_field => field, :customized => Issue.new)
    helper = Module.new do
      def wikitoolbar_for(field_id, preview_url)
        tag.div(:id => "editor-for-#{field_id}")
      end
    end
    Redmine::WikiFormatting.stubs(:helper_for).returns(helper)

    html = render_erb("<%= custom_field_tag_with_label(:issue, value, :wiki_toolbar => true) %>", :value => value)
    assert_select_in html, "label[for=issue_custom_field_values_#{field.id}]"
    assert_select_in html, "textarea#issue_custom_field_values_#{field.id} + div#editor-for-issue_custom_field_values_#{field.id}"
  end

  def test_setting_textarea_with_wiki_toolbar
    with_settings :text_formatting => 'common_mark' do
      html = render_erb("<%= setting_textarea(:welcome_text, :rows => 5, :wiki_toolbar => true) %>")
      assert_select_in html, 'label[for=settings_welcome_text]'
      assert_select_in html, 'div.jstBlock textarea#settings_welcome_text.wiki-edit[rows="5"]'
    end
  end

  def test_wikitoolbar_for_should_render_toolbar_adopting_the_field
    with_settings :text_formatting => 'common_mark' do
      html = nil
      assert_deprecated(/wikitoolbar_for is deprecated/, Rails.application.deprecators[:redmine]) do
        html = render_erb("<%= wikitoolbar_for('issue_description', '/issues/preview') %>")
      end

      assert_select_in html, 'div.jstBlock[hidden][data-wiki-toolbar-field-id-value=issue_description]' do
        assert_select 'div.jstEditor textarea', 0
        assert_select 'div.wiki-preview#preview_issue_description'
      end
    end
  end

  def test_wikitoolbar_for_should_render_nothing_without_text_formatting
    with_settings :text_formatting => '' do
      assert_nil wikitoolbar_for('issue_description')
    end
  end

  def test_wikitoolbar_for_should_render_nothing_without_buttons
    helper = Module.new {include Redmine::WikiToolbar::Helper}
    Redmine::WikiFormatting.stubs(:helper_for).returns(helper)

    assert_deprecated(/wikitoolbar_for is deprecated/, Rails.application.deprecators[:redmine]) do
      assert_nil wikitoolbar_for('issue_description')
    end
  end

  def test_heads_for_wiki_formatter_should_only_define_image_mime_types
    with_settings :text_formatting => 'common_mark' do
      heads_for_wiki_formatter
      heads_for_wiki_formatter
      header_tags = content_for(:header_tags)

      assert_include 'var wikiImageMimeTypes = ', header_tags
      assert_equal 1, header_tags.scan('wikiImageMimeTypes').size
      assert_not_include 'jstoolbar', header_tags
    end
  end

  private

  # Renders the helpers from a template, as in the views
  def render_erb(template, locals = {})
    render(:inline => template, :locals => locals) # rubocop:disable Rails/RenderInline
  end
end
