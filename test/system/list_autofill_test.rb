# frozen_string_literal: true

require_relative '../application_system_test_case'

class ListAutofillSystemTest < ApplicationSystemTestCase
  def setup
    super
    log_user('jsmith', 'jsmith')
  end

  def test_autofill_textile_unordered_list
    with_settings :text_formatting => 'textile' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').send_keys('* First item')
        find('#issue_description').send_keys(:enter)

        assert_equal(
          "* First item\n" \
          "* ",
          find('#issue_description').value
        )
      end
    end
  end

  def test_autofill_textile_ordered_list
    with_settings :text_formatting => 'textile' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').send_keys('# First item')
        find('#issue_description').send_keys(:enter)

        assert_equal(
          "# First item\n" \
          "# ",
          find('#issue_description').value
        )
      end
    end
  end

  def test_remove_list_marker_for_empty_item
    with_settings :text_formatting => 'textile' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').send_keys('* First item')
        find('#issue_description').send_keys(:enter)
        find('#issue_description').send_keys(:enter)  # Press Enter on empty line removes the marker

        assert_equal(
          "* First item\n",
          find('#issue_description').value
        )
      end
    end
  end

  def test_autofill_markdown_unordered_list
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').send_keys('- First item')
        find('#issue_description').send_keys(:enter)
        assert_equal(
          "- First item\n" \
          "- ",
          find('#issue_description').value
        )

        fill_in 'Description', with: ''
        find('#issue_description').send_keys('* First item')
        find('#issue_description').send_keys(:enter)
        assert_equal(
          "* First item\n" \
          "* ",
          find('#issue_description').value
        )

        fill_in 'Description', with: ''
        find('#issue_description').send_keys('+ First item')
        find('#issue_description').send_keys(:enter)
        assert_equal(
          "+ First item\n" \
          "+ ",
          find('#issue_description').value
        )
      end
    end
  end

  def test_autofill_with_markdown_ordered_list
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').send_keys('1. First item')
        find('#issue_description').send_keys(:enter)

        assert_equal(
          "1. First item\n" \
          "2. ",
          find('#issue_description').value
        )
      end
    end
  end

  def test_autofill_with_markdown_ordered_list_using_parenthesis
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').send_keys('1) First item')
        find('#issue_description').send_keys(:enter)

        assert_equal(
          "1) First item\n" \
          "2) ",
          find('#issue_description').value
        )
      end
    end
  end

  def test_autofill_with_markdown_unchecked_task_list
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').send_keys('- [ ] First item')
        find('#issue_description').send_keys(:enter)

        assert_equal(
          "- [ ] First item\n" \
          "- [ ] ",
          find('#issue_description').value
        )

        fill_in 'Description', with: ''
        find('#issue_description').send_keys('1. [ ] First item')
        find('#issue_description').send_keys(:enter)

        assert_equal(
          "1. [ ] First item\n" \
          "2. [ ] ",
          find('#issue_description').value
        )
      end
    end
  end

  def test_autofill_with_markdown_checked_task_list
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').send_keys('- [x] First item')
        find('#issue_description').send_keys(:enter)

        assert_equal(
          "- [x] First item\n" \
          "- [ ] ",
          find('#issue_description').value
        )

        fill_in 'Description', with: ''
        find('#issue_description').send_keys('1. [x] First item')
        find('#issue_description').send_keys(:enter)

        assert_equal(
          "1. [x] First item\n" \
          "2. [ ] ",
          find('#issue_description').value
        )
      end
    end
  end

  def test_textile_nested_list_autofill
    with_settings :text_formatting => 'textile' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').send_keys('* Parent item')
        find('#issue_description').send_keys(:enter)
        find('#issue_description').send_keys(:backspace, :backspace)  # Remove auto-filled marker
        find('#issue_description').send_keys('** Child item')
        find('#issue_description').send_keys(:enter)
        find('#issue_description').send_keys(:backspace, :backspace, :backspace)  # Remove auto-filled marker
        find('#issue_description').send_keys("*** Grandchild item")
        find('#issue_description').send_keys(:enter)

        assert_equal(
          "* Parent item\n" \
          "** Child item\n" \
          "*** Grandchild item\n" \
          "*** ",
          find('#issue_description').value
        )
      end
    end
  end

  def test_common_mark_nested_list_autofill
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').send_keys('- Parent item')
        find('#issue_description').send_keys(:enter)
        find('#issue_description').send_keys(:backspace, :backspace)  # Remove auto-filled marker
        find('#issue_description').send_keys('  - Child item')
        find('#issue_description').send_keys(:enter)

        assert_equal(
          "- Parent item\n" \
          "  - Child item\n" \
          "  - ",
          find('#issue_description').value
        )

        find('#issue_description').send_keys(:backspace, :backspace, :backspace, :backspace)  # Remove auto-filled marker
        find('#issue_description').send_keys('    - Grandchild item')
        find('#issue_description').send_keys(:enter)

        assert_equal(
          "- Parent item\n" \
          "  - Child item\n" \
          "    - Grandchild item\n" \
          "    - ",
          find('#issue_description').value
        )
      end
    end
  end

  def test_common_mark_mixed_list_types
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').send_keys('1. First numbered item')
        find('#issue_description').send_keys(:enter)
        find('#issue_description').send_keys(:backspace, :backspace, :backspace)  # Remove auto-filled numbered list marker
        find('#issue_description').send_keys('   - Nested bullet item')
        find('#issue_description').send_keys(:enter)

        assert_equal(
          "1. First numbered item\n" \
          "   - Nested bullet item\n" \
          "   - ",
          find('#issue_description').value
        )

        find('#issue_description').send_keys(:backspace, :backspace, :backspace, :backspace, :backspace)  # Remove auto-filled numbered list marker
        find('#issue_description').send_keys('2. Second numbered item')
        find('#issue_description').send_keys(:enter)

        assert_equal(
          "1. First numbered item\n" \
          "   - Nested bullet item\n" \
          "2. Second numbered item\n" \
          "3. ",
          find('#issue_description').value
        )
      end
    end
  end

  def test_remove_list_marker_with_single_halfwidth_space_variants
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').click

        # Half-width space only → should remove marker
        find('#issue_description').send_keys('1. First item', :enter)
        assert_equal("1. First item\n2. ", find('#issue_description').value)
        find('#issue_description').send_keys(:enter)
        assert_equal("1. First item\n", find('#issue_description').value)

        fill_in 'Description', with: ''
        # Full-width space only → should NOT remove marker
        find('#issue_description').send_keys('1. First item', :enter)
        find('#issue_description').send_keys(:backspace, :backspace, :backspace)
        find('#issue_description').send_keys("2.　", :enter)
        assert_equal("1. First item\n2.　\n", find('#issue_description').value)

        fill_in 'Description', with: ''
        # Two or more spaces → should NOT remove marker
        find('#issue_description').send_keys('1. First item', :enter)
        find('#issue_description').send_keys(:backspace, :backspace, :backspace)
        find('#issue_description').send_keys("2.  ", :enter)
        assert_equal("1. First item\n2.  \n3. ", find('#issue_description').value)
      end
    end
  end

  def test_no_autofill_when_content_is_missing_or_invalid_marker
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').click

        # Marker only with no content → should not trigger insert
        find('#issue_description').send_keys('1.', :enter)
        assert_equal("1.\n", find('#issue_description').value)

        fill_in 'Description', with: ''
        # Invalid marker pattern (e.g. double dot) → should not trigger insert
        find('#issue_description').send_keys('1.. Invalid marker', :enter)
        assert_equal("1.. Invalid marker\n", find('#issue_description').value)
      end
    end
  end

  def test_autofill_ignored_with_none_text_formatting
    with_settings :text_formatting => '' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').click

        # Unsupported format → no autofill should occur
        find('#issue_description').send_keys('* First item', :enter)
        assert_equal("* First item\n", find('#issue_description').value)
      end
    end
  end

  def test_marker_not_inserted_on_empty_line
    with_settings :text_formatting => 'textile' do
      visit '/projects/ecookbook/issues/new'

      within('form#issue-form') do
        find('#issue_description').click

        # Pressing enter on an empty line → should not trigger insert
        find('#issue_description').send_keys(:enter)
        assert_equal("\n", find('#issue_description').value)
      end
    end
  end

  def test_autofill_in_full_text_custom_field_without_toolbar
    field = UserCustomField.create!(:name => 'Long text', :field_format => 'text',
                                    :text_formatting => 'full', :editable => true)
    with_settings :text_formatting => 'common_mark' do
      visit '/my/account'

      # Wiki toolbar without its buttons and preview inside div.form-field
      within("div.form-field div.jstBlock:has(#user_custom_field_values_#{field.id})") do
        assert_selector "div.jstEditor #user_custom_field_values_#{field.id}"
        assert_no_selector '.jstTabs'
        textarea = find("#user_custom_field_values_#{field.id}")
        textarea.send_keys('* First item', :enter)
        assert_equal("* First item\n* ", textarea.value)
      end
    end
  end

  def test_autofill_preserves_undo_and_redo_history
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      textarea = find('#issue_description')
      textarea.send_keys('* item one', :enter, 'item two')
      assert_equal "* item one\n* item two", textarea.value

      10.times { textarea.send_keys([modifier_key, 'z']) }
      assert_equal '', textarea.value

      10.times { textarea.send_keys([modifier_key, :shift, 'z']) }
      assert_equal "* item one\n* item two", textarea.value
    end
  end

  def test_remove_list_marker_is_undoable
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      textarea = find('#issue_description')
      textarea.send_keys('* item one', :enter, :enter)
      assert_equal "* item one\n", textarea.value

      textarea.send_keys([modifier_key, 'z'])
      assert_equal "* item one\n* ", textarea.value
    end
  end

  def test_remove_list_marker_keeps_selection_collapsed
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      textarea = find('#issue_description')
      textarea.send_keys('* item one', :enter)
      assert_equal "* item one\n* ", textarea.value

      page.execute_script(<<~JS, textarea)
        const el = arguments[0]
        window._nonCollapsedSelection = false
        const orig = el.setSelectionRange.bind(el)
        el.setSelectionRange = function(start, end, ...rest) {
          if (start !== end) window._nonCollapsedSelection = true
          return orig(start, end, ...rest)
        }
      JS

      textarea.send_keys(:enter)
      assert_equal "* item one\n", textarea.value
      assert_equal false, page.evaluate_script('window._nonCollapsedSelection')
    end
  end

  def test_autofill_scrolls_caret_into_view
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      textarea = find('#issue_description')
      lines = (1..30).map { |i| "* item #{i}" }.join("\n")
      page.execute_script(<<~JS, textarea, lines)
        const el = arguments[0]
        el.value = arguments[1]
        el.focus()
        el.setSelectionRange(el.value.length, el.value.length)
        el.scrollTop = el.scrollHeight
      JS

      scroll_before = page.evaluate_script('arguments[0].scrollTop', textarea)
      assert_operator scroll_before, :>, 0

      textarea.send_keys(:enter)
      assert_equal "#{lines}\n* ", textarea.value

      scroll_after = page.evaluate_script('arguments[0].scrollTop', textarea)
      assert_operator scroll_after, :>, scroll_before
    end
  end

  def test_autofill_falls_back_when_exec_command_is_unavailable
    with_settings :text_formatting => 'common_mark' do
      visit '/projects/ecookbook/issues/new'

      page.execute_script('document.execCommand = undefined')

      textarea = find('#issue_description')
      textarea.send_keys('* item one', :enter)
      assert_equal "* item one\n* ", textarea.value

      textarea.send_keys(:enter)
      assert_equal "* item one\n", textarea.value
    end
  end

  private

  def modifier_key
    osx? ? :command : :control
  end
end
