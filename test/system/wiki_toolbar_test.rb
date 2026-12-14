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

class WikiToolbarTest < ApplicationSystemTestCase
  def test_toolbar_should_be_moved_before_the_textarea
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    within '#issue_description_and_toolbar' do
      assert_selector 'div.jstBlock div.jstEditor textarea#issue_description'
      assert_selector 'div.jstBlock div.jstTabs + div.jstEditor'
    end
  end

  def test_wrap_selection_using_textile
    with_settings :text_formatting => 'textile' do
      log_user('jsmith', 'jsmith')
      visit '/projects/ecookbook/issues/new'

      fill_in 'Description', :with => 'Some text'
      select_text 'issue_description', 5, 9
      find('button.jstb_strong').click
      assert_equal 'Some *text*', find('#issue_description').value

      fill_in 'Description', :with => 'Some text'
      select_text 'issue_description', 0, 4
      find('button.jstb_link').click
      assert_equal '[[Some]] text', find('#issue_description').value
    end
  end

  def test_wrap_lines_using_common_mark
    with_settings :text_formatting => 'common_mark' do
      log_user('jsmith', 'jsmith')
      visit '/projects/ecookbook/issues/new'

      fill_in 'Description', :with => "## Title"
      find('button.jstb_h1').click
      assert_equal '# Title', find('#issue_description').value

      fill_in 'Description', :with => "first\nsecond"
      select_text 'issue_description', 0, 12
      find('button.jstb_ol').click
      assert_equal "1. first\n1. second", find('#issue_description').value

      select_text 'issue_description', 0, 18
      find('button.jstb_bq').click
      assert_equal "> 1. first\n> 1. second", find('#issue_description').value

      select_text 'issue_description', 0, 22
      find('button.jstb_unbq').click
      assert_equal "1. first\n1. second", find('#issue_description').value

      fill_in 'Description', :with => 'code'
      find('button.jstb_pre').click
      assert_equal "```\ncode\n```", find('#issue_description').value
    end
  end

  def test_insert_table_using_common_mark
    with_settings :text_formatting => 'common_mark' do
      log_user('jsmith', 'jsmith')
      visit '/projects/ecookbook/issues/new'

      find('button.jstb_table').click
      within 'div.jstBlock table.table-generator' do
        button = find('button[title="2×3"]')
        button.hover
        assert_selector 'td.selected-cell', :count => 6
        button.click
      end
      assert_no_selector 'table.table-generator'
      assert_equal "|A |B |\n|--|--|\n|  |  |\n|  |  |\n|  |  |\n", find('#issue_description').value
    end
  end

  def test_insert_table_using_textile
    with_settings :text_formatting => 'textile' do
      log_user('jsmith', 'jsmith')
      visit '/projects/ecookbook/issues/new'

      find('button.jstb_table').click
      find('table.table-generator button[title="2×1"]').click
      assert_equal "|_.A|_.B|\n|  |  |\n", find('#issue_description').value
    end
  end

  def test_insert_highlighted_code
    with_settings :text_formatting => 'common_mark' do
      log_user('jsmith', 'jsmith')
      visit '/projects/ecookbook/issues/new'

      fill_in 'Description', :with => 'puts 1'
      find('button.jstb_precode').click
      within('ul.jstMenu') {click_button 'ruby'}
      assert_no_selector 'ul.jstMenu'
      assert_equal "``` ruby\nputs 1\n```\n", find('#issue_description').value
    end
  end

  def test_insert_macro
    with_settings :text_formatting => 'common_mark' do
      log_user('jsmith', 'jsmith')
      visit '/projects/ecookbook/issues/new'

      find('button.wiki-toolbar-button-macro').click
      within('ul.wiki-toolbar-macro-menu') {find('button[data-wiki-toolbar-name-param=include]').click}
      assert_no_selector 'ul.wiki-toolbar-macro-menu'
      assert_equal '{{include()}}', find('#issue_description').value

      fill_in 'Description', :with => 'image.png'
      select_text 'issue_description', 0, 9
      find('button.wiki-toolbar-button-macro').click
      within('ul.wiki-toolbar-macro-menu') {find('button[data-wiki-toolbar-name-param=thumbnail]').click}
      assert_equal '{{thumbnail(image.png)}}', find('#issue_description').value

      fill_in 'Description', :with => ''
      find('button.wiki-toolbar-button-macro').click
      within('ul.wiki-toolbar-macro-menu') {find('button[data-wiki-toolbar-name-param=macro_list]').click}
      assert_equal '{{macro_list}}', find('#issue_description').value

      fill_in 'Description', :with => 'details'
      find('button.wiki-toolbar-button-macro').click
      within('ul.wiki-toolbar-macro-menu') {find('button[data-wiki-toolbar-name-param=collapse]').click}
      assert_equal "{{collapse()\ndetails\n}}", find('#issue_description').value
    end
  end

  def test_menus_should_close_with_escape_outside_click_or_toggle
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    find('button.jstb_precode').click
    assert_selector 'button.jstb_precode[aria-expanded=true]'
    assert_selector 'ul.jstMenu button:focus'
    find('ul.jstMenu button:focus').send_keys(:arrow_down)
    assert_selector 'ul.jstMenu li:nth-child(2) button:focus'
    find('ul.jstMenu button:focus').send_keys(:escape)
    assert_no_selector 'ul.jstMenu'
    assert_selector 'button.jstb_precode[aria-expanded=false]:focus'

    find('button.jstb_table').click
    assert_selector 'button.jstb_table[aria-expanded=true]'
    assert_selector 'table.table-generator'
    find('table.table-generator button:focus').send_keys(:arrow_right, :arrow_down)
    assert_selector 'table.table-generator td.selected-cell', :count => 4
    find('button.jstb_table').click
    assert_no_selector 'table.table-generator'
    assert_selector 'button.jstb_table[aria-expanded=false]'

    find('button.jstb_precode').click
    find('button.jstb_table').click
    assert_no_selector 'ul.jstMenu'
    assert_selector 'button.jstb_precode[aria-expanded=false]'
    assert_selector 'table.table-generator'
    find('#issue_subject').click
    assert_no_selector 'table.table-generator'
    assert_selector 'button.jstb_table[aria-expanded=false]'
  end

  def test_menu_button_should_reopen_menu_after_a_press_released_elsewhere
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    find('button.jstb_table').click
    assert_selector 'table.table-generator'
    page.driver.browser.action.move_to(find('button.jstb_table').native).click_and_hold
      .move_to(find('#issue_subject').native).release.perform
    assert_no_selector 'table.table-generator'

    find('button.jstb_table').click
    assert_selector 'table.table-generator'
    assert_selector 'button.jstb_table[aria-expanded=true]'
  end

  def test_menu_should_close_when_focus_leaves_it
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    find('button.jstb_precode').click
    assert_selector 'ul.jstMenu button:focus'
    page.execute_script("document.querySelector('#issue_subject').focus()")
    assert_no_selector 'ul.jstMenu'
    assert_selector 'button.jstb_precode[aria-expanded=false]'
  end

  def test_menu_should_be_navigated_with_arrow_home_and_end_keys_and_left_with_tab
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    find('button.jstb_precode').click
    assert_selector 'ul.jstMenu li:first-child button:focus'
    find('ul.jstMenu button:focus').send_keys(:arrow_right)
    assert_selector 'ul.jstMenu li:first-child button:focus'
    find('ul.jstMenu button:focus').send_keys(:arrow_left)
    assert_selector 'ul.jstMenu li:first-child button:focus'
    find('ul.jstMenu button:focus').send_keys(:end)
    # The menu is in the top layer, so it is not clipped by the form as Selenium assumes
    assert_selector 'ul.jstMenu li:last-child button:focus', visible: :all
    find('ul.jstMenu button:focus', visible: :all).send_keys(:home)
    assert_selector 'ul.jstMenu li:first-child button:focus'
    find('ul.jstMenu button:focus').send_keys(:tab)
    assert_no_selector 'ul.jstMenu'

    find('button.jstb_table').click
    find('table.table-generator button:focus').send_keys(:arrow_down, :end)
    assert_selector 'table.table-generator tr:nth-child(2) td:last-child button:focus'
    find('table.table-generator button:focus').send_keys(:home)
    assert_selector 'table.table-generator tr:nth-child(2) td:first-child button:focus'
    find('table.table-generator button:focus').send_keys(:tab)
    assert_no_selector 'table.table-generator'
  end

  def test_full_width_custom_field_should_have_toolbar
    field = IssueCustomField.create!(:name => 'Long text', :field_format => 'text', :full_width_layout => '1',
                                     :text_formatting => 'full', :is_for_all => true, :tracker_ids => [1])
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    assert_selector "div.jstBlock div.jstEditor textarea#issue_custom_field_values_#{field.id}"
    find("#issue_custom_field_values_#{field.id}").click
    find("div.jstBlock:has(#issue_custom_field_values_#{field.id}) button.jstb_strong").click
    assert_equal '****', find("#issue_custom_field_values_#{field.id}").value
  end

  def test_preview_should_send_attachments_and_toggle_toolbar
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    fill_in 'Description', :with => 'Preview *me*'
    click_link 'Preview'
    within 'div.jstBlock' do
      assert_selector 'div.wiki-preview', :visible => true, :text => 'Preview me'
      assert_selector 'div.jstElements', :visible => false
      assert_selector 'a.tab-preview.selected[aria-selected=true]'
    end
    click_link 'Edit'
    assert_selector 'div.jstElements', :visible => true
    assert_equal 'issue_description', page.evaluate_script('document.activeElement.id')
  end

  def test_wiki_page_editor
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/wiki/CookBook_documentation/edit'

    assert_selector 'div.jstBlock div.jstEditor textarea#content_text'
    find('#content_text').click.send_keys([:control, :shift, 'p'])
    assert_selector 'div.wiki-preview', :visible => true, :text => 'CookBook documentation'
  end

  def test_journal_notes_edit_should_keep_textarea_focus
    log_user('admin', 'admin')
    visit '/issues/1'

    within '#change-1' do
      first('a.icon-edit').click
      assert_selector 'div.jstBlock div.jstEditor textarea#journal_1_notes'
    end
    assert_equal 'journal_1_notes', page.evaluate_script('document.activeElement.id')
  end

  def test_custom_button_should_dispatch_button_event
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    assert_selector 'div.jstBlock .jstElements'
    page.execute_script(<<~JS)
      const block = document.querySelector('div.jstBlock')
      block.addEventListener('wiki-toolbar:button', ({ detail: { button, format, editor } }) => {
        editor.wrap(`[${button}:${format}]`, `[/${button}]`)
      })
      const btn = document.createElement('button')
      btn.type = 'button'
      btn.className = 'jstb_custom'
      btn.dataset.action = 'wiki-toolbar#apply'
      btn.dataset.wikiToolbarButtonParam = 'custom'
      block.querySelector('.jstElements').prepend(btn)
    JS

    fill_in 'Description', :with => 'hello'
    select_text('issue_description', 0, 5)
    find('button.jstb_custom').click
    assert_equal '[custom:common_mark]hello[/custom]', find('#issue_description').value
  end

  def test_table_menu_should_stay_inside_toolbar_bounds
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    assert_selector 'button.jstb_table'
    page.execute_script("document.querySelector('div.jstBlock').style.width = '750px'")
    find('button.jstb_table').click
    assert_selector 'table.table-generator'
    overflow = page.evaluate_script(<<~JS)
      (() => {
        const block = document.querySelector('div.jstBlock').getBoundingClientRect()
        const menu = document.querySelector('table.table-generator').getBoundingClientRect()
        return menu.right > block.right || menu.left < block.left
      })()
    JS
    assert_equal false, overflow
  end

  def test_precode_menu_should_not_be_clipped_by_the_form
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    find('button.jstb_precode').click
    assert_selector '.jstMenu'
    visible = page.evaluate_script(<<~JS)
      (() => {
        const menu = document.querySelector('.jstMenu')
        const rect = menu.getBoundingClientRect()
        return menu.contains(document.elementFromPoint(rect.left + rect.width / 2, rect.bottom - 5))
      })()
    JS
    assert visible
  end

  def test_menu_should_flip_above_button_near_viewport_bottom
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    assert_selector 'button.jstb_table'
    page.execute_script(<<~JS)
      document.querySelector('div.jstBlock').style.marginTop = '1000px'
      const rect = document.querySelector('button.jstb_table').getBoundingClientRect()
      window.scrollTo(0, window.scrollY + rect.bottom - window.innerHeight + 40)
    JS
    find('button.jstb_table').click
    assert_selector 'table.table-generator'
    flipped = page.evaluate_script(<<~JS)
      (() => {
        const button = document.querySelector('button.jstb_table').getBoundingClientRect()
        const menu = document.querySelector('table.table-generator').getBoundingClientRect()
        return menu.bottom <= button.top + 1 && menu.top >= 0
      })()
    JS
    assert flipped
  end

  def test_menu_should_follow_button_when_toolbar_container_scrolls
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    assert_selector 'button.jstb_table'
    page.execute_script(<<~JS)
      const block = document.querySelector('div.jstBlock')
      block.style.marginBottom = '1000px'
      Object.assign(block.parentElement.style, { height: '400px', overflow: 'auto' })
    JS
    find('button.jstb_table').click
    assert_selector 'table.table-generator'
    attached = page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      document.querySelector('div.jstBlock').parentElement.scrollTop = 30
      requestAnimationFrame(() => requestAnimationFrame(() => {
        const button = document.querySelector('button.jstb_table').getBoundingClientRect()
        const menu = document.querySelector('table.table-generator').getBoundingClientRect()
        done(Math.abs(menu.top - button.bottom) < 1)
      }))
    JS
    assert attached
  end

  def test_custom_menu_without_popover_attribute_should_open_in_top_layer
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    assert_selector 'button.jstb_table'
    page.execute_script(<<~JS)
      const block = document.querySelector('#issue_description').closest('div.jstBlock')
      block.querySelector('.jstElements').insertAdjacentHTML('afterbegin', `
        <button type="button" class="jstb_custom_menu" data-action="wiki-toolbar#toggleMenu"
                data-wiki-toolbar-menu-param="custom">Custom</button>`)
      block.insertAdjacentHTML('beforeend', `
        <template data-wiki-toolbar-menu="custom">
          <div class="custom-menu"><button type="button">Item</button></div>
        </template>`)
    JS
    find('button.jstb_custom_menu').click
    assert_selector '.custom-menu'
    state = page.evaluate_script(<<~JS)
      (() => {
        const button = document.querySelector('button.jstb_custom_menu').getBoundingClientRect()
        const menu = document.querySelector('.custom-menu')
        const style = getComputedStyle(menu)
        return {
          open: menu.matches(':popover-open'),
          below: Math.abs(menu.getBoundingClientRect().top - button.bottom) < 1,
          border: style.borderTopWidth,
          background: style.backgroundColor
        }
      })()
    JS
    assert_equal({'open' => true, 'below' => true, 'border' => '0px', 'background' => 'rgba(0, 0, 0, 0)'}, state)

    find('#issue_subject').click
    assert_no_selector '.custom-menu'
  end

  def test_custom_menu_should_close_with_escape_and_focus_its_button
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    assert_selector 'button.jstb_table'
    page.execute_script(<<~JS)
      const block = document.querySelector('#issue_description').closest('div.jstBlock')
      block.querySelector('.jstElements').insertAdjacentHTML('afterbegin', `
        <button type="button" class="jstb_custom_menu" data-action="wiki-toolbar#toggleMenu"
                data-wiki-toolbar-menu-param="custom">Custom</button>`)
      block.insertAdjacentHTML('beforeend', `
        <template data-wiki-toolbar-menu="custom">
          <div class="custom-menu"><button type="button">Item</button></div>
        </template>`)
    JS
    # Opens the menu without focusing its button, as clicking does in Safari
    page.execute_script(<<~JS)
      document.querySelector('#issue_description').focus()
      document.querySelector('button.jstb_custom_menu').click()
    JS
    find('.custom-menu button:focus').send_keys(:escape)
    assert_no_selector '.custom-menu'
    assert_selector 'button.jstb_custom_menu[aria-expanded=false]:focus'
  end

  def test_inherited_syntax_value_should_load_syntax_module_and_keep_format_in_events
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    assert_selector 'div.jstBlock .jstElements'
    page.execute_script(<<~JS)
      const block = document.createElement('div')
      block.id = 'custom_md_block'
      block.className = 'jstBlock'
      block.dataset.controller = 'wiki-toolbar'
      block.dataset.wikiToolbarFormatValue = 'custom_md'
      block.dataset.wikiToolbarSyntaxValue = 'common_mark'
      block.innerHTML = `
        <div class="jstElements" data-wiki-toolbar-target="toolbar">
          <button type="button" class="jstb_strong" data-action="wiki-toolbar#apply" data-wiki-toolbar-button-param="strong"></button>
          <button type="button" class="jstb_custom" data-action="wiki-toolbar#apply" data-wiki-toolbar-button-param="custom"></button>
        </div>
        <div class="jstEditor" data-wiki-toolbar-target="editor">
          <textarea id="custom_md_field" data-wiki-toolbar-target="field"></textarea>
        </div>
      `
      block.addEventListener('wiki-toolbar:button', ({ detail: { button, format, editor } }) => {
        editor.wrap(`[${button}:${format}]`, `[/${button}]`)
      })
      document.body.append(block)
    JS

    fill_in 'custom_md_field', :with => 'hello'
    select_text('custom_md_field', 0, 5)
    find('#custom_md_block button.jstb_strong').click
    assert_equal '**hello**', find('#custom_md_field').value

    select_text('custom_md_field', 0, 9)
    find('#custom_md_block button.jstb_custom').click
    assert_equal '[custom:custom_md]**hello**[/custom]', find('#custom_md_field').value
  end

  def test_toolbar_button_preserves_undo_and_redo
    with_settings :text_formatting => 'common_mark' do
      log_user('jsmith', 'jsmith')
      visit '/projects/ecookbook/issues/new'

      textarea = find('#issue_description')
      textarea.send_keys('hello')
      select_text('issue_description', 0, 5)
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

  def test_keyboard_shortcut_preserves_undo_and_redo
    with_settings :text_formatting => 'common_mark' do
      log_user('jsmith', 'jsmith')
      visit '/projects/ecookbook/issues/new'

      textarea = find('#issue_description')
      textarea.send_keys('hello')
      select_text('issue_description', 0, 5)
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
      visit '/projects/ecookbook/issues/new'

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
    osx? ? :command : :control
  end

  def select_text(id, start, finish)
    page.execute_script("document.getElementById('#{id}').setSelectionRange(#{start}, #{finish})")
  end
end
