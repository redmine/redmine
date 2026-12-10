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

class TooltipTest < ApplicationSystemTestCase
  def test_hovering_an_element_with_title_should_show_tooltip
    log_user('jsmith', 'jsmith')
    visit '/issues/1'

    find('#content .contextual span.icon-actions[title="Actions"]', match: :first).hover
    assert_selector '#hover-tooltip', text: 'Actions'
    assert_selector '#content .contextual span.icon-actions[aria-describedby="hover-tooltip"]:not([title])'

    find('#content h2').hover
    assert_no_selector '#hover-tooltip'
    assert_selector '#content .contextual span.icon-actions[title="Actions"]:not([aria-describedby])', count: 2
  end

  def test_tooltip_should_be_shown_above_modal_dialog
    log_user('jsmith', 'jsmith')
    visit '/projects/ecookbook/issues/new'

    find('a.icon-help[onclick*="trackers_description"]').click
    within 'dialog.modal[open]' do
      find('#trackers_description dt a', match: :first).hover
    end
    # A tooltip outside the top layer would be hidden behind the modal dialog
    assert_selector '#hover-tooltip:popover-open', text: 'Select tracker'
  end
end
