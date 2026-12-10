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

class TrackersTest < ApplicationSystemTestCase
  def test_reorder_trackers_by_dragging
    log_user('admin', 'admin')
    visit '/trackers'
    handle = find('table.trackers tbody tr:first-child .sort-handle')
    last_row = find('table.trackers tbody tr:last-child')
    page.driver.browser.action.click_and_hold(handle.native).move_to(last_row.native, 0, 5).release.perform

    assert page.has_css?('table.trackers tbody tr:last-child td.name', text: 'Bug')
    assert page.has_no_css?('.sort-handle.ajax-loading')
    assert_equal [2, 3, 1], Tracker.sorted.pluck(:id)
  end

  def test_reorder_trackers_should_restore_the_order_on_network_error
    log_user('admin', 'admin')
    visit '/trackers'
    handle = find('table.trackers tbody tr:first-child .sort-handle')
    page.execute_script("window.fetch = () => Promise.reject(new TypeError('Failed to fetch'))")
    last_row = find('table.trackers tbody tr:last-child')
    accept_alert('0') do
      page.driver.browser.action.click_and_hold(handle.native).move_to(last_row.native, 0, 5).release.perform
    end

    assert page.has_css?('table.trackers tbody tr:first-child td.name', text: 'Bug')
    assert page.has_no_css?('.sort-handle.ajax-loading')
    assert_equal [1, 2, 3], Tracker.sorted.pluck(:id)
  end
end
