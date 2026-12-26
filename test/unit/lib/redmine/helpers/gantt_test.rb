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

require_relative '../../../../test_helper'

class Redmine::Helpers::GanttHelperTest < Redmine::HelperTest
  include ProjectsHelper
  include IssuesHelper
  include QueriesHelper
  include AvatarsHelper

  include ERB::Util

  def setup
    setup_with_controller
    User.current = User.find(1)
  end

  def today
    @today ||= Date.today
  end
  private :today

  def gantt_start
    @gantt.date_from
  end
  private :gantt_start

  def gantt_end
    @gantt.date_to
  end
  private :gantt_end

  # Creates a Gantt chart for a 4 week span
  def create_gantt(project=Project.generate!, options={})
    @project = project
    @gantt = Redmine::Helpers::Gantt.new(options)
    @gantt.project = @project
    @gantt.query = IssueQuery.new(:project => @project, :name => 'Gantt')
    @gantt.view = self
    @gantt.instance_variable_set(:@date_from, options[:date_from] || (today - 14))
    @gantt.instance_variable_set(:@date_to, options[:date_to] || (today + 14))
  end
  private :create_gantt

  test "#number_of_rows with one project should return the number of rows just for that project" do
    p1, p2 = Project.generate!, Project.generate!
    i1, i2 = Issue.generate!(:project => p1), Issue.generate!(:project => p2)
    create_gantt(p1)
    assert_equal 2, @gantt.number_of_rows
  end

  test "#number_of_rows with no project should return the total number of rows for all the projects, recursively" do
    p1, p2 = Project.generate!, Project.generate!
    create_gantt(nil)
    # fix the return value of #number_of_rows_on_project() to an arbitrary value
    # so that we really only test #number_of_rows
    @gantt.stubs(:number_of_rows_on_project).returns(7)
    # also fix #projects because we want to test #number_of_rows in isolation
    @gantt.stubs(:projects).returns(Project.all)
    # actual test
    assert_equal Project.count*7, @gantt.number_of_rows
  end

  test "#number_of_rows should not exceed max_rows option" do
    p = Project.generate!
    5.times do
      Issue.generate!(:project => p)
    end
    create_gantt(p)
    @gantt.render
    assert_equal 6, @gantt.number_of_rows
    assert !@gantt.truncated
    create_gantt(p, :max_rows => 3)
    @gantt.render
    assert_equal 3, @gantt.number_of_rows
    assert @gantt.truncated
  end

  test "#number_of_rows_on_project should count 0 for an empty the project" do
    create_gantt
    assert_equal 0, @gantt.number_of_rows_on_project(@project)
  end

  test "#number_of_rows_on_project should count the number of issues without a version" do
    create_gantt
    @project.issues << Issue.generate!(:project => @project, :fixed_version => nil)
    assert_equal 2, @gantt.number_of_rows_on_project(@project)
  end

  test "#number_of_rows_on_project should count the number of issues on versions, including cross-project" do
    create_gantt
    version = Version.generate!
    @project.versions << version
    @project.issues << Issue.generate!(:project => @project, :fixed_version => version)
    assert_equal 3, @gantt.number_of_rows_on_project(@project)
  end

  test "#gantt_version_row_key should distinguish a shared version rendered under different projects" do
    create_gantt
    version = Version.generate!
    other_project = Project.generate!

    first_key = @gantt.send(:gantt_version_row_key, version, @project)
    second_key = @gantt.send(:gantt_version_row_key, version, other_project)

    assert_equal "version-#{version.id}-project-#{@project.id}", first_key
    assert_equal "version-#{version.id}-project-#{other_project.id}", second_key
    assert_not_equal first_key, second_key
  end

  def setup_subjects
    create_gantt
    @project.enabled_module_names = [:issue_tracking]
    @tracker = Tracker.generate!
    @project.trackers << @tracker
    @version = Version.generate!(:effective_date => (today + 7), :sharing => 'none')
    @project.versions << @version
    @issue = Issue.generate!(:fixed_version => @version,
                               :subject => "gantt#line_for_project",
                               :tracker => @tracker,
                               :project => @project,
                               :done_ratio => 30,
                               :start_date => (today - 1),
                               :due_date => (today + 7))
    @project.issues << @issue
  end
  private :setup_subjects

  test "#subjects should render project rows with expanders" do
    create_gantt

    # A parent with only subprojects and no issues or versions of its own.
    parent_project = @project

    # A project with an issue that is not assigned to a version.
    issue_project = Project.generate_with_parent!(parent_project)
    Issue.generate!(:project => issue_project, :fixed_version => nil)

    # A project with an issue assigned to its own version.
    version_project = Project.generate_with_parent!(parent_project)
    version = Version.generate!(:project => version_project)
    Issue.generate!(:project => version_project, :fixed_version => version)

    subjects = @gantt.subjects
    [issue_project, version_project, parent_project].each do |project|
      assert_select_in subjects, "div.gantt-row[data-gantt-row-key='project-#{project.id}']" do
        assert_select 'a[href=?]', "/projects/#{project.identifier}", :text => project.name
        assert_select '.expander', 1
      end
    end
    assert_select_in subjects, 'div.gantt-row[data-gantt-row-type=project][style*="--gantt-row-indent:4px"]'
  end

  test "#subjects should render parent issue expanders without querying children" do
    create_gantt
    version1 = Version.generate!(:project => @project)
    version2 = Version.generate!(:project => @project)
    parent_same_version = Issue.generate!(:project => @project, :fixed_version => version1)
    Issue.generate!(:project => @project, :parent_issue_id => parent_same_version.id, :fixed_version => version1)
    parent_other_version = Issue.generate!(:project => @project, :fixed_version => version1)
    Issue.generate!(:project => @project, :parent_issue_id => parent_other_version.id, :fixed_version => version2)

    children_queries = 0
    callback = lambda do |*, payload|
      next if payload[:name] == 'SCHEMA' || payload[:cached]

      children_queries += 1 if payload[:sql].match?(/WHERE\s+[`"]?issues[`"]?\.[`"]?parent_id[`"]?\s*=/i)
    end

    subjects = nil
    ActiveSupport::Notifications.subscribed(callback, 'sql.active_record') do
      subjects = @gantt.subjects
    end

    assert_equal 0, children_queries
    assert_select_in subjects, "div.gantt-row[data-gantt-row-key='issue-#{parent_same_version.id}']" do
      assert_select '.expander', 1
    end
    assert_select_in subjects, "div.gantt-row[data-gantt-row-key='issue-#{parent_other_version.id}']" do
      assert_select '.expander', 0
    end
  end

  test "#subjects version should be rendered" do
    setup_subjects
    @output_buffer = @gantt.subjects
    assert_select "div.gantt-row[data-gantt-row-type=version] a", /#{@version.name}/
    assert_select 'div.gantt-row[data-gantt-row-type=version][style*="--gantt-row-indent:24px"]'
  end

  test "project rows should reference their nearest displayed ancestor across every pane" do
    # Project hierarchy (all projects are public unless marked private):
    # root
    # |-- hidden (private)
    # |   `-- hidden_child (private)
    # |       `-- descendant
    # |           `-- child
    # `-- sibling
    # hidden_root (private)
    # `-- other_root
    #     `-- other_child
    root = Project.generate!
    hidden = Project.generate!(:parent_id => root.id, :is_public => false)
    hidden_child = Project.generate!(:parent_id => hidden.id, :is_public => false)
    descendant = Project.generate!(:parent_id => hidden_child.id)
    child = Project.generate!(:parent_id => descendant.id)
    sibling = Project.generate!(:parent_id => root.id)
    hidden_root = Project.generate!(:is_public => false)
    other_root = Project.generate!(:parent_id => hidden_root.id)
    other_child = Project.generate!(:parent_id => other_root.id)

    # Expected parents in the displayed tree; nil means a root row.
    expected_parents = {
      root => nil,
      descendant => root,
      child => descendant,
      sibling => root,
      other_root => nil,
      other_child => other_root
    }

    # Give each expected project an issue so it is included in the Gantt chart.
    expected_parents.each_key {|project| Issue.generate!(:project => project)}

    # Use a non-admin user with no membership in the private projects.
    # Render a cross-project Gantt chart with a status column.
    User.current = User.find(2)
    create_gantt(nil)
    @gantt.query.column_names = [:status]

    [
      @gantt.subjects,
      @gantt.lines,
      @gantt.selected_column_content(:column => @gantt.query.columns.last)
    ].each do |html|
      # Private projects must not have rows in any pane.
      [hidden, hidden_child, hidden_root].each do |project|
        assert_select_in html, "[data-gantt-row-key=project-#{project.id}]", 0
      end

      expected_parents.each do |project, expected_parent|
        assert_select_in html, "[data-gantt-row-key=project-#{project.id}]", 1 do |rows|
          if expected_parent
            assert_equal "project-#{expected_parent.id}", rows.first['data-gantt-parent-row-key']
          else
            assert_nil rows.first['data-gantt-parent-row-key']
          end
        end
      end
    end
  end

  test "#subjects version without assigned issues should not be rendered" do
    setup_subjects
    @version = Version.generate!(:effective_date => (today + 14),
                                       :sharing => 'none',
                                       :name => 'empty_version')
    @project.versions << @version
    @output_buffer = @gantt.subjects
    assert_select "div.gantt-row[data-gantt-row-type=version] a", :text => /#{@version.name}/, :count => 0
  end

  test "#subjects issue should be rendered" do
    setup_subjects
    @output_buffer = @gantt.subjects
    assert_select "div.gantt-row[data-gantt-row-type=issue]", /#{@issue.subject}/
    # subject 62px: 44px + 18px(collapse/expand icon's width)
    assert_select 'div.gantt-row[data-gantt-row-type=issue][style*="--gantt-row-indent:62px"]'
  end

  test "#subjects issue assigned to a shared version of another project should be rendered" do
    setup_subjects
    p = Project.generate!
    p.enabled_module_names = [:issue_tracking]
    @shared_version = Version.generate!(:sharing => 'system')
    p.versions << @shared_version
    # Reassign the issue to a shared version of another project
    @issue = Issue.generate!(:fixed_version => @shared_version,
                                   :subject => "gantt#assigned_to_shared_version",
                                   :tracker => @tracker,
                                   :project => @project,
                                   :done_ratio => 30,
                                   :start_date => (today - 1),
                                   :due_date => (today + 7))
    @project.issues << @issue
    @output_buffer = @gantt.subjects
    assert_select "div.gantt-row[data-gantt-row-type=issue]", /#{@issue.subject}/
  end

  test "#subjects issue with subtasks should indent subtasks" do
    setup_subjects
    attrs = {:project => @project, :tracker => @tracker, :fixed_version => @version}
    @child1 = Issue.generate!(
                       attrs.merge(:subject => 'child1',
                                   :parent_issue_id => @issue.id,
                                   :start_date => (today - 1),
                                   :due_date => (today + 2))
                     )
    @child2 = Issue.generate!(
                       attrs.merge(:subject => 'child2',
                                   :parent_issue_id => @issue.id,
                                   :start_date => today,
                                   :due_date => (today + 7))
                     )
    @grandchild = Issue.generate!(
                          attrs.merge(:subject => 'grandchild',
                                      :parent_issue_id => @child1.id,
                                      :start_date => (today - 1),
                                      :due_date => (today + 2))
                        )
    @output_buffer = @gantt.subjects
    # parent task 44px
    assert_select 'div.gantt-row[data-gantt-row-type=issue][style*="--gantt-row-indent:44px"]', /#{@issue.subject}/
    # children 64px
    assert_select 'div.gantt-row[data-gantt-row-type=issue][style*="--gantt-row-indent:64px"]', /child1/
    # children 76px: 64px + 18px(collapse/expand icon's width)
    assert_select 'div.gantt-row[data-gantt-row-type=issue][style*="--gantt-row-indent:82px"]', /child2/
    # grandchild 96px: 84px + 18px(collapse/expand icon's width)
    assert_select 'div.gantt-row[data-gantt-row-type=issue][style*="--gantt-row-indent:102px"]', /grandchild/, @output_buffer
  end

  test "#lines" do
    create_gantt
    @project.enabled_module_names = [:issue_tracking]
    @tracker = Tracker.generate!
    @project.trackers << @tracker
    @version = Version.generate!(:effective_date => (today + 7))
    @project.versions << @version
    @issue = Issue.generate!(:fixed_version => @version,
                             :subject => "gantt#line_for_project",
                             :tracker => @tracker,
                             :project => @project,
                             :done_ratio => 30,
                             :start_date => (today - 1),
                             :due_date => (today + 7))
    @project.issues << @issue
    @output_buffer = @gantt.lines

    assert_select "div.gantt-row[data-gantt-row-type=project]", 1
    assert_select "div.gantt-row[data-gantt-row-type=project] div.gantt-task-todo"
    assert_select "div.gantt-row[data-gantt-row-type=project] div.gantt-task-start"
    assert_select "div.gantt-row[data-gantt-row-type=project] div.gantt-task-end"
    assert_select "div.gantt-row[data-gantt-row-type=project] div.gantt-task-label", /#{@project.name}/

    assert_select "div.gantt-row[data-gantt-row-type=version] div.gantt-task-todo"
    assert_select "div.gantt-row[data-gantt-row-type=version] div.gantt-task-start"
    assert_select "div.gantt-row[data-gantt-row-type=version] div.gantt-task-end"
    assert_select "div.gantt-row[data-gantt-row-type=version] div.gantt-task-label", /#{@version.name}/

    assert_select "div.gantt-row[data-gantt-row-type=issue] div.gantt-task-todo"
    assert_select "div.gantt-row[data-gantt-row-type=issue] div.gantt-task-label", /#{@issue.done_ratio}/
    assert_select "div.tooltip", /#{@issue.subject}/
  end

  test "#selected_column_content" do
    create_gantt
    issue = Issue.generate!
    @gantt.query.column_names = [:assigned_to]
    issue.update(:assigned_to_id => issue.assignable_users.first.id)
    @project.issues << issue
    # :column => assigned_to
    @output_buffer = @gantt.selected_column_content({:column => @gantt.query.columns.last})
    assert_select "div.gantt-row[data-gantt-row-key='project-#{@project.id}']", :text => ''
    assert_select "div.gantt-row", 2
    assert_select "div.gantt-row[data-gantt-row-key='issue-#{issue.id}']" do
      assert_select 'a.user', :text => issue.assignable_users.first.name
    end
  end

  test "#lines keeps an empty row for an issue without dates" do
    create_gantt
    issue = Issue.generate!(:project => @project, :start_date => nil, :due_date => nil)
    @project.issues << issue

    @output_buffer = @gantt.lines

    assert_select "div.gantt-row[data-gantt-row-key='issue-#{issue.id}']" do
      assert_select ".gantt-task", 0
    end
  end

  test "#subject_for_project" do
    create_gantt
    @output_buffer = @gantt.subject_for_project(@project, :format => :html)
    assert_select 'a[href=?]', "/projects/#{@project.identifier}", :text => /#{@project.name}/
  end

  test "#subject_for_project should style overdue projects" do
    create_gantt
    @project.stubs(:overdue?).returns(true)
    @output_buffer = @gantt.subject_for_project(@project, :format => :html)
    assert_select 'div span.project-overdue'
  end

  test "#subject_for_version" do
    create_gantt
    version = Version.generate!(:name => 'Foo', :effective_date => today, :project => @project)
    @output_buffer = @gantt.subject_for_version(version, :format => :html)
    assert_select 'a[href=?]', "/versions/#{version.to_param}", :text => /Foo/
  end

  test "#subject_for_version should style overdue versions" do
    create_gantt
    version = Version.generate!(:name => 'Foo', :effective_date => today, :project => @project)
    version.stubs(:overdue?).returns(true)
    @output_buffer = @gantt.subject_for_version(version, :format => :html)
    assert_select 'div span.version-overdue'
  end

  test "#subject_for_version should style behind schedule versions" do
    create_gantt
    version = Version.generate!(:name => 'Foo', :effective_date => today, :project => @project)
    version.stubs(:behind_schedule?).returns(true)
    @output_buffer = @gantt.subject_for_version(version, :format => :html)
    assert_select 'div span.version-behind-schedule'
  end

  test "#subject_for_issue" do
    create_gantt
    issue = Issue.generate!(:project => @project)
    @output_buffer = @gantt.subject_for_issue(issue, :format => :html)
    assert_select 'div', :text => /#{issue.subject}/
    assert_select 'a[href=?]', "/issues/#{issue.to_param}", :text => /#{issue.tracker.name} ##{issue.id}/
  end

  test "#subject_for_issue should style overdue issues" do
    create_gantt
    issue = Issue.generate!(:project => @project)
    issue.stubs(:overdue?).returns(true)
    @output_buffer = @gantt.subject_for_issue(issue, :format => :html)
    assert_select 'div span.issue-overdue'
  end

  test "#subject should add a positioned div" do
    create_gantt
    @output_buffer = @gantt.subject('subject', :format => :html)
    assert_select 'div[style*="--gantt-row-top:"]', :text => 'subject'
  end

  test "#subject should use the indent option to move the div to the right" do
    create_gantt
    @output_buffer = @gantt.subject('subject', :format => :html, :indent => 40)
    # subject 52px: 40px(indent) + 12px(collapse/expand icon's width)
    assert_select 'div[style*="--gantt-row-indent:58px"]'
  end

  test "#line_for_project" do
    create_gantt
    @project.stubs(:start_date).returns(today - 7)
    @project.stubs(:due_date).returns(today + 7)
    @output_buffer = @gantt.line_for_project(@project, :format => :html)
    assert_select "div.gantt-task-label", :text => @project.name
  end

  test "#line_for_version" do
    create_gantt
    version = Version.generate!(:name => 'Foo', :project => @project)
    version.stubs(:start_date).returns(today - 7)
    version.stubs(:due_date).returns(today + 7)
    version.stubs(:visible_fixed_issues => stub(:completed_percent => 30))
    @output_buffer = @gantt.line_for_version(version, :format => :html)
    assert_select "div.gantt-task-label", :text => /Foo/
    assert_select "div.gantt-task-label", :text => /30%/
  end

  test "#line_for_version should not escape project and version names in label" do
    create_gantt(nil)
    project = Project.generate!(:name => 'Q&A')
    version = Version.generate!(:name => 'R&D', :project => project, :effective_date => today + 7)
    version.stubs(:start_date).returns(today - 7)

    @gantt.expects(:pdf_task).with(anything, anything, anything, 'Q&A -R&D 0%', version)
    @gantt.line_for_version(version, :format => :pdf)
  end

  test "#line_for_issue" do
    create_gantt
    issue = Issue.generate!(:project => @project, :start_date => today - 7, :due_date => today + 7, :done_ratio => 30)
    @output_buffer = @gantt.line_for_issue(issue, :format => :html)
    assert_select "div.gantt-task-label", :text => /#{issue.status.name}/
    assert_select "div.gantt-task-label", :text => /30%/
    assert_select "div.tooltip", /#{issue.subject}/
  end

  test "#line todo line should start from the starting point on the left" do
    create_gantt
    @output_buffer = @gantt.line(today - 7, today + 7, 30, false, 'line', :format => :html, :zoom => 4)
    assert_select 'div.gantt-task-todo[style*="--gantt-task-start:28px"]', 1
  end

  test "#line todo line should appear if it ends on the leftmost date in the gantt" do
    create_gantt
    [gantt_start - 1, gantt_start].each do |start_date|
      @output_buffer = @gantt.line(start_date, gantt_start, 30, false, 'line', :format => :html, :zoom => 4)
      # the leftmost date (Date.today - 14 days)
      assert_select 'div.gantt-task-todo[style*="--gantt-task-start:0px"]', 1, @output_buffer
      assert_select 'div.gantt-task-todo[style*="--gantt-task-width:4px"]', 1, @output_buffer
    end
  end

  test "#line todo line should appear if it starts on the rightmost date in the gantt" do
    create_gantt
    [gantt_end, gantt_end + 1].each do |end_date|
      @output_buffer = @gantt.line(gantt_end, end_date, 30, false, 'line', :format => :html, :zoom => 4)
      # the rightmost date (Date.today + 14 days)
      assert_select 'div.gantt-task-todo[style*="--gantt-task-start:112px"]', 1, @output_buffer
      assert_select 'div.gantt-task-todo[style*="--gantt-task-width:4px"]', 1, @output_buffer
    end
  end

  test "#line todo line should be the total width" do
    create_gantt
    @output_buffer = @gantt.line(today - 7, today + 7, 30, false, 'line', :format => :html, :zoom => 4)
    assert_select 'div.gantt-task-todo[style*="--gantt-task-width:60px"]', 1
  end

  test "#line late line should start from the starting point on the left" do
    create_gantt
    @output_buffer = @gantt.line(today - 7, today + 7, 30, false, 'line', :format => :html, :zoom => 4)
    assert_select 'div.gantt-task-late[style*="--gantt-task-start:28px"]', 1
  end

  test "#line late line should be the total delayed width" do
    create_gantt
    @output_buffer = @gantt.line(today - 7, today + 7, 30, false, 'line', :format => :html, :zoom => 4)
    assert_select 'div.gantt-task-late[style*="--gantt-task-width:32px"]', 1
  end

  test "#line late line should be the same width as task_todo if start date and end date are the same day" do
    create_gantt
    @output_buffer = @gantt.line(today - 7, today - 7, 0, false, 'line', :format => :html, :zoom => 4)
    assert_select 'div.gantt-task-late[style*="--gantt-task-width:4px"]', 1
    assert_select 'div.gantt-task-todo[style*="--gantt-task-width:4px"]', 1
  end

  test "#line late line should be the same width as task_todo if start date and today are the same day" do
    create_gantt
    @output_buffer = @gantt.line(today, today, 0, false, 'line', :format => :html, :zoom => 4)
    assert_select 'div.gantt-task-late[style*="--gantt-task-width:4px"]', 1
    assert_select 'div.gantt-task-todo[style*="--gantt-task-width:4px"]', 1
  end

  test "#line done line should start from the starting point on the left" do
    create_gantt
    @output_buffer = @gantt.line(today - 7, today + 7, 30, false, 'line', :format => :html, :zoom => 4)
    assert_select 'div.gantt-task-done[style*="--gantt-task-start:28px"]', 1
  end

  test "#line done line should be the width for the done ratio" do
    create_gantt
    @output_buffer = @gantt.line(today - 7, today + 7, 30, false, 'line', :format => :html, :zoom => 4)
    # 15 days * 4 px * 30% = 18 px
    assert_select 'div.gantt-task-done[style*="--gantt-task-width:18px"]', 1
  end

  test "#line done line should be the total width for 100% done ratio" do
    create_gantt
    @output_buffer = @gantt.line(today - 7, today + 7, 100, false, 'line', :format => :html, :zoom => 4)
    # 15 days * 4 px = 60 px
    assert_select 'div.gantt-task-done[style*="--gantt-task-width:60px"]', 1
  end

  test "#line done line should be the total width for 100% done ratio with same start and end dates" do
    create_gantt
    @output_buffer = @gantt.line(today + 7, today + 7, 100, false, 'line', :format => :html, :zoom => 4)
    assert_select 'div.gantt-task-done[style*="--gantt-task-width:4px"]', 1
  end

  test "#line done line should not be the total done width if the gantt starts after start date" do
    create_gantt
    @output_buffer = @gantt.line(today - 16, today - 2, 30, false, 'line', :format => :html, :zoom => 4)
    assert_select 'div.gantt-task-done[style*="--gantt-task-start:0px"]', 1
    assert_select 'div.gantt-task-done[style*="--gantt-task-width:10px"]', 1
  end

  test "#line small done ratio should not produce a negative width" do
    create_gantt
    @output_buffer = @gantt.line(today - 7, today - 3, 1, false, 'line', :format => :html, :zoom => 2)
    assert_select 'div.gantt-task-done[style*="--gantt-task-width:0px"]', 1
  end

  test "#line starting marker should appear at the start date" do
    create_gantt
    @output_buffer = @gantt.line(today - 7, today + 7, 30, true, 'line', :format => :html, :zoom => 4)
    assert_select "div.gantt-task-start", 1
    assert_select 'div.gantt-task-start[style*="--gantt-task-start:28px"]', 1
    # starting marker on the leftmost boundary of the gantt
    @output_buffer = @gantt.line(gantt_start, today + 7, 30, true, 'line', :format => :html, :zoom => 4)
    assert_select 'div.gantt-task-start[style*="--gantt-task-start:0px"]', 1
  end

  test "#line starting marker should not appear if the start date is before gantt start date" do
    create_gantt
    @output_buffer = @gantt.line(gantt_start - 2, today + 7, 30, true, 'line', :format => :html, :zoom => 4)
    assert_select "div.gantt-task-start", 0
  end

  test "#line ending marker should appear at the end date" do
    create_gantt
    @output_buffer = @gantt.line(today - 7, today + 7, 30, true, 'line', :format => :html, :zoom => 4)
    assert_select "div.gantt-task-end", 1
    assert_select 'div.gantt-task-end[style*="--gantt-task-start:88px"]', 1
    # ending marker on the rightmost boundary of the gantt
    @output_buffer = @gantt.line(today - 7, gantt_end, 30, true, 'line', :format => :html, :zoom => 4)
    assert_select 'div.gantt-task-end[style*="--gantt-task-start:116px"]', 1
  end

  test "#line ending marker should not appear if the end date is before gantt start date" do
    create_gantt
    @output_buffer = @gantt.line(gantt_start - 30, gantt_start - 21, 30, true, 'line', :format => :html)
    assert_select "div.gantt-task-end", 0
  end

  test "#line label should appear at the far left, even if it's before gantt start date" do
    create_gantt
    @output_buffer = @gantt.line(gantt_start - 30, gantt_start - 21, 30, true, 'line', :format => :html)
    assert_select "div.gantt-task-label", :text => 'line'
  end

  test "#column_content_for_issue" do
    create_gantt
    @gantt.query.column_names = [:assigned_to]
    issue = Issue.generate!
    issue.update(:assigned_to_id => issue.assignable_users.first.id)
    @project.issues << issue
    # :column => assigned_to
    options = {:column => @gantt.query.columns.last, :top => 64, :format => :html}
    @output_buffer = @gantt.column_content_for_issue(issue, options)

    assert_select "div.gantt-row[data-gantt-row-key='issue-#{issue.id}']"
    assert_includes @output_buffer, column_content(options[:column], issue)
  end

  def test_sort_issues_no_date
    project = Project.generate!
    issue1 = Issue.generate!(:subject => "test", :project => project)
    issue2 = Issue.generate!(:subject => "test", :project => project)
    assert issue1.root_id < issue2.root_id
    child1 = Issue.generate!(:parent_issue_id => issue1.id, :subject => 'child',
                             :project => project)
    child2 = Issue.generate!(:parent_issue_id => issue1.id, :subject => 'child',
                             :project => project)
    child3 = Issue.generate!(:parent_issue_id => child1.id, :subject => 'child',
                             :project => project)
    assert_equal child1.root_id, child2.root_id
    assert child1.lft < child2.lft
    assert child3.lft < child2.lft
    issues = [child3, child2, child1, issue2, issue1]
    Redmine::Helpers::Gantt.sort_issues!(issues)
    assert_equal [issue1.id, child1.id, child3.id, child2.id, issue2.id],
                 issues.map{|v| v.id}
  end

  def test_sort_issues_root_only
    project = Project.generate!
    issue1 = Issue.generate!(:subject => "test", :project => project)
    issue2 = Issue.generate!(:subject => "test", :project => project)
    issue3 = Issue.generate!(:subject => "test", :project => project,
                             :start_date => (today - 1))
    issue4 = Issue.generate!(:subject => "test", :project => project,
                             :start_date => (today - 2))
    issues = [issue4, issue3, issue2, issue1]
    Redmine::Helpers::Gantt.sort_issues!(issues)
    assert_equal [issue1.id, issue2.id, issue4.id, issue3.id],
                 issues.map{|v| v.id}
  end

  def test_sort_issues_tree
    project = Project.generate!
    issue1 = Issue.generate!(:subject => "test", :project => project)
    issue2 = Issue.generate!(:subject => "test", :project => project,
                             :start_date => (today - 2))
    issue1_child1 =
      Issue.generate!(:parent_issue_id => issue1.id, :subject => 'child',
                      :project => project)
    issue1_child2 =
      Issue.generate!(:parent_issue_id => issue1.id, :subject => 'child',
                      :project => project, :start_date => (today - 10))
    issue1_child1_child1 =
      Issue.generate!(:parent_issue_id => issue1_child1.id, :subject => 'child',
                      :project => project, :start_date => (today - 8))
    issue1_child1_child2 =
      Issue.generate!(:parent_issue_id => issue1_child1.id, :subject => 'child',
                      :project => project, :start_date => (today - 9))
    issue1_child1_child1_logic = Redmine::Helpers::Gantt.sort_issue_logic(issue1_child1_child1)
    assert_equal [[today - 10, issue1.id], [today - 9, issue1_child1.id],
                  [today - 8, issue1_child1_child1.id]],
                 issue1_child1_child1_logic
    issue1_child1_child2_logic = Redmine::Helpers::Gantt.sort_issue_logic(issue1_child1_child2)
    assert_equal [[today - 10, issue1.id], [today - 9, issue1_child1.id],
                  [today - 9, issue1_child1_child2.id]],
                 issue1_child1_child2_logic
    issues = [issue1_child1_child2, issue1_child1_child1, issue1_child2,
              issue1_child1, issue2, issue1].each(&:reload)
    Redmine::Helpers::Gantt.sort_issues!(issues)
    assert_equal [issue1.id, issue1_child2.id, issue1_child1.id,
                  issue1_child1_child2.id, issue1_child1_child1.id, issue2.id],
                 issues.map{|v| v.id}
  end

  def test_sort_issues_with_missing_ancestors_batches_queries_per_level
    project = Project.generate!
    root1 = Issue.generate!(:subject => 'root1', :project => project, :start_date => today - 5)
    mid1 = Issue.generate!(:parent_issue_id => root1.id, :subject => 'mid1', :project => project)
    leaf1 = Issue.generate!(:parent_issue_id => mid1.id, :subject => 'leaf1', :project => project, :start_date => today - 1)

    root2 = Issue.generate!(:subject => 'root2', :project => project, :start_date => today - 10)
    mid2 = Issue.generate!(:parent_issue_id => root2.id, :subject => 'mid2', :project => project)
    leaf2 = Issue.generate!(:parent_issue_id => mid2.id, :subject => 'leaf2', :project => project, :start_date => today - 2)

    # Omit mid1, mid2, root1, root2 from the list to force 2 levels of ancestor loading
    issues = Issue.where(:id => [leaf1.id, leaf2.id]).order(:id).to_a
    expected = issues.sort_by {|i| Redmine::Helpers::Gantt.sort_issue_logic(i)}.map(&:id)

    issues = Issue.where(:id => [leaf1.id, leaf2.id]).order(:id).to_a
    queries = 0
    callback = lambda {|*, payload| queries += 1 unless payload[:name] == 'SCHEMA' || payload[:cached]}
    ActiveSupport::Notifications.subscribed(callback, 'sql.active_record') do
      Redmine::Helpers::Gantt.sort_issues!(issues)
    end

    assert_equal expected, issues.map(&:id)
    assert_equal 2, queries
  end

  def test_sort_versions
    project = Project.generate!
    versions = []
    versions << Version.create!(:project => project, :name => 'test1')
    versions << Version.create!(:project => project, :name => 'test2', :effective_date => '2013-10-25')
    versions << Version.create!(:project => project, :name => 'test3')
    versions << Version.create!(:project => project, :name => 'test4', :effective_date => '2013-10-02')

    assert_equal versions.sort, Redmine::Helpers::Gantt.sort_versions!(versions.dup)
  end

  def test_magick_text
    create_gantt
    MiniMagick.stubs(:imagemagick7?).returns(false)
    assert_equal "'foo\\'bar\\\\baz%w'", @gantt.send(:magick_text, "foo'bar\\baz%w")
  end

  def test_magick_text_with_imagemagick7
    create_gantt
    MiniMagick.stubs(:imagemagick7?).returns(true)
    assert_equal "'foo\\\\'bar\\\\\\\\baz%%w'", @gantt.send(:magick_text, "foo'bar\\baz%w")
  end
end
