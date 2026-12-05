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

class CustomFieldsTest < Redmine::IntegrationTest
  def test_wiki_toolbar_should_be_displayed_for_full_text_formatting_custom_fields
    log_user('admin', 'admin')
    {
      VersionCustomField => ['/projects/ecookbook/versions/new', 'version'],
      ProjectCustomField => ['/projects/ecookbook/settings', 'project'],
      TimeEntryActivityCustomField => ['/enumerations/new?type=TimeEntryActivity', 'enumeration'],
      DocumentCustomField => ['/projects/ecookbook/documents/new', 'document'],
      GroupCustomField => ['/groups/new', 'group'],
      TimeEntryCustomField => ['/issues/1/edit', 'time_entry']
    }.each do |klass, (path, prefix)|
      cf = klass.generate!(:field_format => 'text', :text_formatting => 'full')
      get path
      assert_response :success
      assert_select "div.jstBlock:has(textarea##{prefix}_custom_field_values_#{cf.id})" do
        assert_select 'div.jstTabs .jstElements'
        assert_select "div.jstEditor textarea##{prefix}_custom_field_values_#{cf.id}"
      end
    end
  end
end
