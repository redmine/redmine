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

require_relative '../application_system_test_case'

class KeyboardShortcutsTest < ApplicationSystemTestCase
  def test_keyboard_shortcuts_to_switch_edit_preview_tabs
    log_user('jsmith', 'jsmith')
    visit 'issues/new'

    fill_in 'Description', :with => 'new issue description'

    # Switch to preview using control + shift + p
    find('#issue_description').click.send_keys([:control, :shift, 'p'])
    find 'div.wiki-preview', :visible => true, :text => 'new issue description'

    # Switch to edit using control + shift + p
    page.find('body').send_keys([:control, :shift, 'p'])
    find 'div.wiki-preview', :visible => false
    find 'textarea.wiki-edit', :visible => true

    # Switch back to preview using command + shift + p
    find('#issue_description').click.send_keys([:command, :shift, 'p'])
    find 'div.wiki-preview', :visible => true, :text => 'new issue description'

    # Switch to edit using control + shift + p
    page.find('body').send_keys([:command, :shift, 'p'])
    find 'div.wiki-preview', :visible => false
    find 'textarea.wiki-edit', :visible => true
  end

  def test_keyboard_shortcuts_should_switch_to_edit_tab_the_last_previewed_tab
    log_user('jsmith', 'jsmith')
    visit 'issues/1/edit'

    page.first(:link, 'Edit').click
    # Preview issue description by clicking the Preview tab
    page.find('#issue_description_and_toolbar').click_link('Preview')
    find 'div#preview_issue_description', :visible => true

    # Preview issue notes by clicking the Preview tab
    page.find('fieldset:nth-child(3)').click_link('Preview')
    find 'div#preview_issue_notes', :visible => true

    page.find('body').send_keys([:command, :shift, 'p'])
    find 'textarea#issue_notes', :visible => true
    find 'div#preview_issue_notes', :visible => false
  end

  def test_keyboard_shortcuts_for_wiki_toolbar_buttons_using_textile
    with_settings :text_formatting => 'textile' do
      log_user('jsmith', 'jsmith')
      visit 'issues/new'

      find('#issue_description').click.send_keys([modifier_key, 'b'])
      assert_equal '**', find('#issue_description').value

      # Clear textarea value
      fill_in 'Description', :with => ''
      find('#issue_description').send_keys([modifier_key, 'u'])
      assert_equal '++', find('#issue_description').value

      # Clear textarea value
      fill_in 'Description', :with => ''
      find('#issue_description').send_keys([modifier_key, 'i'])
      assert_equal '__', find('#issue_description').value
    end
  end

  def test_keyboard_shortcuts_for_wiki_toolbar_buttons_using_markdown
    with_settings :text_formatting => 'common_mark' do
      log_user('jsmith', 'jsmith')
      visit 'issues/new'

      find('#issue_description').click.send_keys([modifier_key, 'b'])
      assert_equal '****', find('#issue_description').value

      # Clear textarea value
      fill_in 'Description', :with => ''
      find('#issue_description').send_keys([modifier_key, 'u'])
      assert_equal '<u></u>', find('#issue_description').value

      # Clear textarea value
      fill_in 'Description', :with => ''
      find('#issue_description').send_keys([modifier_key, 'i'])
      assert_equal '**', find('#issue_description').value
    end
  end

  def test_keyboard_shortcuts_keys_should_be_shown_in_button_title
    log_user('jsmith', 'jsmith')
    visit 'issues/new'

    within('.jstBlock .jstElements') do
      assert_equal "Strong (#{modifier_key_title}B)", find('button.jstb_strong')['title']
      assert_equal "Italic (#{modifier_key_title}I)", find('button.jstb_em')['title']
      # assert button without shortcut
      assert_equal "Deleted", find('button.jstb_del')['title']
    end
  end

  def test_wiki_toolbar_button_preserves_undo_and_redo
    with_settings :text_formatting => 'common_mark' do
      log_user('jsmith', 'jsmith')
      visit 'issues/new'

      textarea = find('#issue_description')
      textarea.send_keys('hello')
      page.execute_script('arguments[0].setSelectionRange(0, 5)', textarea)
      find('button.jstb_strong').click
      assert_equal '**hello**', textarea.value

      textarea.send_keys([modifier_key, 'z'])
      assert_equal 'hello', textarea.value

      textarea.send_keys([modifier_key, 'z'])
      assert_equal '', textarea.value

      textarea.send_keys([modifier_key, :shift, 'z'])
      assert_equal 'hello', textarea.value

      textarea.send_keys([modifier_key, :shift, 'z'])
      assert_equal '**hello**', textarea.value
    end
  end

  def test_wiki_toolbar_shortcut_preserves_undo_and_redo
    with_settings :text_formatting => 'common_mark' do
      log_user('jsmith', 'jsmith')
      visit 'issues/new'

      textarea = find('#issue_description')
      textarea.send_keys('hello')
      page.execute_script('arguments[0].setSelectionRange(0, 5)', textarea)
      textarea.send_keys([modifier_key, 'i'])
      assert_equal '*hello*', textarea.value

      textarea.send_keys([modifier_key, 'z'])
      assert_equal 'hello', textarea.value

      textarea.send_keys([modifier_key, :shift, 'z'])
      assert_equal '*hello*', textarea.value
    end
  end

  def test_line_toolbar_button_keeps_selection_collapsed_and_preserves_undo
    with_settings :text_formatting => 'common_mark' do
      log_user('jsmith', 'jsmith')
      visit 'issues/new'

      textarea = find('#issue_description')
      textarea.send_keys('hello')

      page.execute_script(<<~JS, textarea)
        const el = arguments[0]
        window._nonCollapsedSelection = false
        const orig = el.setSelectionRange.bind(el)
        el.setSelectionRange = function(start, end, ...rest) {
          if (start !== end) window._nonCollapsedSelection = true
          return orig(start, end, ...rest)
        }
      JS

      find('button.jstb_h1').click
      assert_equal '# hello', textarea.value
      assert_equal false, page.evaluate_script('window._nonCollapsedSelection')

      textarea.send_keys([modifier_key, 'z'])
      assert_equal 'hello', textarea.value

      textarea.send_keys([modifier_key, :shift, 'z'])
      assert_equal '# hello', textarea.value
    end
  end

  private

  def modifier_key
    modifier = osx? ? "command" : "control"
    modifier.to_sym
  end

  def modifier_key_title
    osx? ? "⌘" : "Ctrl+"
  end
end
