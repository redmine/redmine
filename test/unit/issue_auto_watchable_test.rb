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

class IssueAutoWatchableTest < ActiveSupport::TestCase
  def setup
    User.current = nil
  end

  def test_auto_watch_should_add_watcher_if_option_is_enabled
    issue = Issue.find(1)
    user = User.find(2)
    user.pref.auto_watch_on = ['issue_created']
    user.pref.save

    assert_difference 'Watcher.count', 1 do
      issue.auto_watch(user, 'issue_created')
    end
    assert issue.watched_by?(user)
  end

  def test_auto_watch_should_not_add_watcher_if_option_is_disabled
    issue = Issue.find(1)
    user = User.find(2)
    user.pref.auto_watch_on = []
    user.pref.save

    assert_no_difference 'Watcher.count' do
      issue.auto_watch(user, 'issue_created')
    end
  end

  def test_auto_watch_should_add_watcher_without_add_issue_watchers_permission
    Role.find(1).remove_permission!(:add_issue_watchers)
    issue = Issue.find(1)
    user = User.find(2)
    user.pref.auto_watch_on = ['issue_created']
    user.pref.save

    assert_difference 'Watcher.count', 1 do
      issue.auto_watch(user, 'issue_created')
    end
    assert issue.watched_by?(user)
  end

  def test_auto_watch_should_not_add_watcher_if_user_cannot_view_issue
    Role.find(1).remove_permission!(:view_issues)
    issue = Issue.find(1)
    user = User.find(2)
    user.pref.auto_watch_on = ['issue_created']
    user.pref.save

    assert_no_difference 'Watcher.count' do
      issue.auto_watch(user, 'issue_created')
    end
  end

  def test_auto_watch_should_not_add_locked_user
    issue = Issue.find(1)
    user = User.find(2)
    user.pref.auto_watch_on = ['issue_created']
    user.pref.save
    user.lock!

    assert_no_difference 'Watcher.count' do
      issue.auto_watch(user, 'issue_created')
    end
  end

  def test_auto_watch_should_not_add_watcher_twice
    issue = Issue.find(1)
    user = User.find(2)
    user.pref.auto_watch_on = ['issue_created']
    user.pref.save
    issue.add_watcher(user)

    assert_no_difference 'Watcher.count' do
      issue.auto_watch(user, 'issue_created')
    end
  end

  def test_auto_watch_should_not_add_watcher_if_a_group_of_the_user_is_watching
    issue = Issue.find(1)
    user = User.find(2)
    user.pref.auto_watch_on = ['issue_created']
    user.pref.save
    group = Group.find(10)
    group.users << user
    issue.add_watcher(group)

    assert_no_difference 'Watcher.count' do
      issue.auto_watch(user, 'issue_created')
    end
  end

  def test_auto_watch_should_ignore_groups_and_nil
    issue = Issue.find(1)

    assert_no_difference 'Watcher.count' do
      issue.auto_watch(Group.find(10), 'issue_assigned_to_me')
      issue.auto_watch(nil, 'issue_assigned_to_me')
    end
  end
end
