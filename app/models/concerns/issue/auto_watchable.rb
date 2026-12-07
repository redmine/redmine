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

module Issue::AutoWatchable
  extend ActiveSupport::Concern

  # Adds user as a watcher if the given auto watch option is enabled
  # in their preferences and they are allowed to watch the issue
  def auto_watch(user, option)
    return unless user.is_a?(User) && user.active? && user.pref.auto_watch_on?(option)
    return unless user.allowed_to?(:add_issue_watchers, project)
    return if !valid_watcher?(user) || watched_by?(user)

    add_watcher(user)
  end

  private

  # Called after_create_commit
  def add_auto_watcher
    auto_watch(author, 'issue_created')
    auto_watch(assigned_to, 'issue_assigned_to_me')
  end
end
